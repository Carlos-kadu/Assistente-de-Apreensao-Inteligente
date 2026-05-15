import base64
import os
from io import BytesIO
from pathlib import Path

from django.conf import settings
from django.template.loader import render_to_string
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import (
    Image as RLImage,
    PageBreak,
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

from apps.custody.models import SeizureRecord

try:
    from xhtml2pdf import pisa
except Exception:  # pragma: no cover - optional runtime dependency
    pisa = None


class SeizurePdfBuilder:
    def build(self, seizure_record: SeizureRecord) -> bytes:
        html_pdf = self._build_from_html_template(seizure_record)
        if html_pdf:
            return html_pdf
        return self._build_with_reportlab_fallback(seizure_record)

    def _build_from_html_template(self, seizure_record: SeizureRecord) -> bytes | None:
        if pisa is None:
            return None

        context = self._build_template_context(seizure_record)
        html = render_to_string("documents/seizure_auto.html", context)

        output = BytesIO()
        result = pisa.CreatePDF(src=html, dest=output, encoding="utf-8")
        if result.err:
            return None
        pdf_bytes = output.getvalue()
        output.close()
        return pdf_bytes

    def _build_template_context(self, seizure_record: SeizureRecord) -> dict:
        items = list(
            seizure_record.items.select_related("form_template").prefetch_related("attachments")
        )
        serialized_items = [self._serialize_item(item) for item in items]
        all_attachments = []
        for index, item_data in enumerate(serialized_items, start=1):
            item_label = item_data.get("title") or f"Item {index}"
            identifier = item_data.get("identifier")
            if identifier:
                item_label = f"{item_label} (ID: {identifier})"
            for image in item_data.get("attachments", []):
                image_src = image.get("src")
                if not image_src:
                    continue
                all_attachments.append(
                    {
                        "src": image_src,
                        "item_label": item_label,
                    }
                )
        return {
            "record": seizure_record,
            "operation_address": self._build_operation_address(seizure_record),
            "suspect_address": self._build_suspect_address(seizure_record),
            "officers": self._build_officers_for_pdf(seizure_record),
            "witnesses_for_pdf": self._build_witnesses_for_pdf(seizure_record),
            "items": serialized_items,
            "all_attachments": all_attachments,
            "relator_signature": self._format_user_signature(seizure_record.created_by),
            "approver_signature": self._format_user_signature(seizure_record.approved_by),
            "header_img_left": self._load_header_image("img38.jpg"),
            "header_img_right": self._load_header_image("img39.jpg"),
        }

    def _build_witnesses_for_pdf(self, seizure_record: SeizureRecord) -> list[dict]:
        witnesses = []
        for witness in (seizure_record.witnesses_json or []):
            if isinstance(witness, dict):
                witnesses.append(witness)

        absent_witness = seizure_record.absent_resident_witness_json or {}
        if (
            seizure_record.resident_absent is True
            and isinstance(absent_witness, dict)
            and self._has_any_witness_value(absent_witness)
        ):
            witnesses.append(absent_witness)
        return witnesses

    def _build_officers_for_pdf(self, seizure_record: SeizureRecord) -> list[dict]:
        officers = []
        authority_name = (seizure_record.authority_name_text or "").strip().lower()
        authority_reg = (seizure_record.authority_registration_text or "").strip()
        for officer in (seizure_record.officers_json or []):
            if not isinstance(officer, dict):
                continue
            name = str(officer.get("name") or "").strip()
            reg = str(officer.get("registration_number") or "").strip()
            is_same_authority = False
            if authority_name and name.lower() == authority_name:
                is_same_authority = True
            if authority_reg and reg and reg == authority_reg:
                is_same_authority = True
            if is_same_authority:
                continue
            officers.append(officer)
        return officers

    def _has_any_witness_value(self, witness: dict) -> bool:
        for value in witness.values():
            if value is None:
                continue
            if str(value).strip():
                return True
        return False

    def _serialize_item(self, item):
        respostas = item.respostas_json.get("respostas", {})
        followups = item.respostas_json.get("followups", {})
        sections = []
        flat_fields = []
        for section in item.form_template.estrutura_json.get("sections", []):
            rows = []
            for question in section.get("perguntas", []):
                qid = question.get("id")
                label = question.get("titulo") or qid
                value = respostas.get(qid)
                q_type = (question.get("tipo") or "").lower()
                value_text = self._format_field_value(value, q_type)
                if qid in followups:
                    followup_lines = []
                    for f_qid, f_value in followups[qid].items():
                        followup_q = self._find_question(question.get("followups", []), f_qid) or {}
                        f_label = followup_q.get("titulo") or f_qid
                        f_qtype = (followup_q.get("tipo") or "").lower()
                        f_value_text = self._format_field_value(f_value, f_qtype)
                        followup_lines.append(f"> {f_label}: {f_value_text}")
                    if followup_lines:
                        value_text = f"{value_text}\n" + "\n".join(followup_lines)

                rows.append({"label": label, "value": value_text})
                flat_fields.append({"label": label, "value": value_text, "type": q_type})
            sections.append({"title": section.get("titulo", ""), "rows": rows})

        attachments = []
        for att in item.attachments.all():
            try:
                if att.file and os.path.exists(att.file.path):
                    ext = os.path.splitext(att.file.name)[1].lower()
                    if ext not in {".jpg", ".jpeg", ".png"}:
                        continue
                    mime = "image/jpeg" if ext in {".jpg", ".jpeg"} else "image/png"
                    with open(att.file.path, "rb") as f:
                        encoded = base64.b64encode(f.read()).decode("ascii")
                        attachments.append({"src": f"data:{mime};base64,{encoded}"})
            except (OSError, ValueError):
                continue

        return {
            "title": item.form_template.name,
            "identifier": item.identifier,
            "sections": sections,
            "dynamic_three_rows": self._build_dynamic_rows(flat_fields, max_cols=2),
            "dynamic_two_rows": self._build_dynamic_rows(flat_fields, max_cols=2),
            "attachments": attachments,
        }

    def _format_field_value(self, value, field_type: str):
        normalized = self._normalize_template_value(value)
        if field_type == "pattern":
            return self._render_pattern_value(value, normalized)
        return normalized

    def _render_pattern_value(self, raw_value, fallback_text: str) -> str:
        sequence = []
        if isinstance(raw_value, list):
            for point in raw_value:
                try:
                    number = int(point)
                    if 0 <= number <= 8:
                        sequence.append(number)
                except (TypeError, ValueError):
                    continue
        elif isinstance(raw_value, str):
            parts = raw_value.replace(" ", "").replace(",", "-").split("-")
            for point in parts:
                if not point:
                    continue
                try:
                    number = int(point)
                    if 0 <= number <= 8:
                        sequence.append(number)
                except ValueError:
                    continue

        if not sequence:
            return fallback_text

        human_sequence = [point + 1 for point in sequence]
        path = " -> ".join(str(point) for point in human_sequence)
        return f"Padrão informado: {path}"

    def _normalize_template_value(self, value):
        if value in (None, ""):
            return "-"
        if isinstance(value, list):
            normalized_values = [str(v).strip() for v in value if str(v).strip()]
            return ", ".join(normalized_values) if normalized_values else "-"
        if isinstance(value, bool):
            return "Sim" if value else "Não"
        text = str(value).strip()
        normalized = text.lower()
        if normalized == "nao":
            return "Não"
        if normalized == "sim":
            return "Sim"
        return text

    def _is_large_field(self, field):
        field_type = (field.get("type") or "").lower()
        label = (field.get("label") or "")
        value = (field.get("value") or "")
        if field_type in {"longtext", "pattern", "multiple_choice", "single_choice", "multiselect", "select"}:
            return True
        if "choice" in field_type:
            return True
        return len(label) > 45 or len(value) > 60

    def _build_dynamic_rows(self, fields, max_cols):
        rows = []
        current_cells = []
        for field in fields:
            cell = {
                "label": field.get("label") or "-",
                "value": field.get("value") or "-",
                "span": 1,
            }
            if self._is_large_field(field):
                if current_cells:
                    rows.append({"cells": current_cells, "empty_cells": [None] * (max_cols - len(current_cells))})
                    current_cells = []
                cell["span"] = max_cols
                rows.append({"cells": [cell], "empty_cells": []})
                continue

            current_cells.append(cell)
            if len(current_cells) == max_cols:
                rows.append({"cells": current_cells, "empty_cells": []})
                current_cells = []

        if current_cells:
            if len(current_cells) == 1:
                current_cells[0]["span"] = max_cols
                rows.append({"cells": current_cells, "empty_cells": []})
            else:
                rows.append({"cells": current_cells, "empty_cells": [None] * (max_cols - len(current_cells))})
        return rows

    def _load_header_image(self, filename: str) -> str | None:
        image_path = (
            Path(settings.BASE_DIR)
            / "apps"
            / "documents"
            / "static"
            / "documents"
            / filename
        )
        if not image_path.exists():
            return None
        mime = "image/jpeg" if image_path.suffix.lower() in {".jpg", ".jpeg"} else "image/png"
        encoded = base64.b64encode(image_path.read_bytes()).decode("ascii")
        return f"data:{mime};base64,{encoded}"

    def _build_with_reportlab_fallback(self, seizure_record: SeizureRecord) -> bytes:
        buffer = BytesIO()
        document = SimpleDocTemplate(
            buffer,
            pagesize=A4,
            leftMargin=16 * mm,
            rightMargin=16 * mm,
            topMargin=16 * mm,
            bottomMargin=16 * mm,
        )

        styles = getSampleStyleSheet()
        title_style = ParagraphStyle(
            "PcdfTitle",
            parent=styles["Title"],
            fontName="Helvetica-Bold",
            fontSize=16,
            leading=20,
            textColor=colors.HexColor("#0D0D0D"),
            alignment=1,
        )
        section_style = ParagraphStyle(
            "PcdfSection",
            parent=styles["Heading2"],
            fontName="Helvetica-Bold",
            fontSize=11,
            leading=14,
            textColor=colors.HexColor("#BEA55A"),
        )
        body_style = styles["BodyText"]
        body_style.fontName = "Helvetica"
        body_style.fontSize = 9
        body_style.leading = 12

        story = [
            self._build_reportlab_header(),
            Spacer(1, 4 * mm),
            Paragraph("AUTO DE APREENSAO", title_style),
            Spacer(1, 2 * mm),
            Paragraph("DADOS DA OPERACAO", section_style),
            self._two_column_table([
                ["Numero do Auto", seizure_record.document_number or "-"],
                ["Numero do Processo", seizure_record.process_number or "-"],
                ["Protocolo", seizure_record.protocol_number or "-"],
                ["Mandado", seizure_record.warrant_number or "-"],
                ["Vara / Juiz", self._build_court_judge_line(seizure_record)],
                ["Operacao", seizure_record.operation.name],
                ["Data do Auto", seizure_record.created_at.strftime("%d/%m/%Y %H:%M")],
                [
                    "Data da Operacao",
                    seizure_record.operation.date.strftime("%d/%m/%Y") if seizure_record.operation.date else "-",
                ],
                [
                    "Data da Diligencia",
                    seizure_record.diligence_date.strftime("%d/%m/%Y") if seizure_record.diligence_date else "-",
                ],
                ["Cidade da Diligencia", seizure_record.diligence_city or "-"],
                ["Endereço da Operação", self._build_operation_address(seizure_record)],
                ["Endereço da Diligência", seizure_record.diligence_address_text or "-"],
                ["Relator", self._format_user_name(seizure_record.created_by)],
                ["Matricula do Relator", self._format_registration(seizure_record.created_by)],
                ["Aprovador", self._format_user_name(seizure_record.approved_by)],
                ["Status", seizure_record.get_status_display()],
            ]),
            Spacer(1, 4 * mm),
            Paragraph("ALVO / VINCULADO", section_style),
            self._two_column_table([
                [
                    "Nome/Razão Social",
                    (seizure_record.suspect.name if seizure_record.suspect else "NÃO IDENTIFICADO").upper(),
                ],
                ["CPF/CNPJ", seizure_record.suspect.cpf if seizure_record.suspect else "-"],
                ["Tipo", seizure_record.suspect.get_type_display() if seizure_record.suspect else "-"],
                ["Endereço do Alvo", self._build_suspect_address(seizure_record)],
                ["Pessoa/Empresa Vinculada", seizure_record.linked_person_text or "-"],
            ]),
            Spacer(1, 4 * mm),
            Paragraph("AUTORIDADE E CIRCUNSTANCIAS", section_style),
            self._two_column_table([
                ["Autoridade Policial", seizure_record.authority_name_text or "-"],
                ["Matricula da Autoridade", seizure_record.authority_registration_text or "-"],
                ["Equipe Impressa", seizure_record.team_name_text or "-"],
                ["Arrombamento Necessario", self._fmt_bool_answer(seizure_record.forced_entry_required)],
                [
                    "Emprego de Forca Contra Coisas",
                    self._fmt_bool_answer(seizure_record.force_against_property_required),
                ],
                ["Morador Ausente", self._fmt_bool_answer(seizure_record.resident_absent)],
                ["Observacoes Complementares", seizure_record.complementary_notes or "-"],
            ]),
            Spacer(1, 4 * mm),
            Paragraph("CHECKLIST JURIDICO-OPERACIONAL (CPP)", section_style),
        ]
        story.append(self._build_legal_checklist_table(seizure_record))
        story.append(Spacer(1, 6 * mm))
        story.append(Paragraph("POLICIAIS PARTICIPANTES", section_style))
        story.append(self._build_officers_table(seizure_record))
        story.append(Spacer(1, 6 * mm))
        story.append(Paragraph("CONTEUDO DO AUTO", section_style))

        items = list(seizure_record.items.select_related("form_template").prefetch_related("attachments"))
        if not items:
            story.append(Paragraph("Nenhum item vinculado.", body_style))
        else:
            for index, item in enumerate(items, start=1):
                if index > 1:
                    story.append(PageBreak())
                header = f"ITEM {index} - {item.form_template.name}".upper()
                if item.identifier:
                    header += f" (ID: {item.identifier})"
                story.append(Paragraph(header, section_style))
                respostas = item.respostas_json.get("respostas", {})
                followups = item.respostas_json.get("followups", {})

                for section in item.form_template.estrutura_json.get("sections", []):
                    story.append(Paragraph(section.get("titulo", "").upper(), body_style))
                    rows = []
                    for question in section.get("perguntas", []):
                        qid = question.get("id")
                        label = question.get("titulo")
                        value = respostas.get(qid)

                        rows.append([label, str(value or "-")])

                        if qid in followups:
                            for f_qid, f_value in followups[qid].items():
                                f_label = self._find_question_label(question.get("followups", []), f_qid)
                                rows.append([f"  > {f_label}", str(f_value or "-")])

                    story.append(self._two_column_table(rows))
                    story.append(Spacer(1, 4 * mm))

                # Add attachments
                attachments = item.attachments.all()
                if attachments:
                    story.append(Spacer(1, 2 * mm))
                    story.append(Paragraph("ANEXOS FOTOGRÁFICOS:", section_style))
                    img_data = []
                    row = []
                    for i, att in enumerate(attachments):
                        try:
                            if os.path.exists(att.file.path):
                                img = RLImage(att.file.path, width=40 * mm, height=30 * mm)
                                row.append(img)
                                if (i + 1) % 4 == 0:
                                    img_data.append(row)
                                    row = []
                        except (OSError, ValueError):
                            continue
                    if row:
                        img_data.append(row)

                    if img_data:
                        story.append(Table(img_data, colWidths=[42 * mm] * 4))

                story.append(Spacer(1, 2 * mm))

        story.append(Spacer(1, 8 * mm))
        story.append(Paragraph("ASSINATURAS", section_style))
        story.append(
            self._two_column_table(
                [
                    ["Relator", self._format_user_signature(seizure_record.created_by)],
                    ["Aprovador", self._format_user_signature(seizure_record.approved_by)],
                ]
            )
        )

        document.build(story)
        pdf_bytes = buffer.getvalue()
        buffer.close()
        return pdf_bytes

    def _header_image_path(self, filename: str) -> str | None:
        image_path = (
            Path(settings.BASE_DIR)
            / "apps"
            / "documents"
            / "static"
            / "documents"
            / filename
        )
        if not image_path.exists():
            return None
        return str(image_path)

    def _build_reportlab_header(self):
        styles = getSampleStyleSheet()
        center_style = ParagraphStyle(
            "PcdfHeaderCenter",
            parent=styles["BodyText"],
            fontName="Helvetica-Bold",
            fontSize=9,
            leading=11,
            alignment=1,
        )
        left_img_path = self._header_image_path("img38.jpg")
        right_img_path = self._header_image_path("img39.jpg")

        left_cell = RLImage(left_img_path, width=23 * mm, height=23 * mm) if left_img_path else ""
        right_cell = RLImage(right_img_path, width=23 * mm, height=23 * mm) if right_img_path else ""
        center_cell = Paragraph(
            "POLÍCIA CIVIL DO DISTRITO FEDERAL<br/>"
            "DIVISAO DE INVESTIGACAO DE FRAUDES - DIFRAUDES<br/>"
            "COORDENACAO DE REPRESSAO A FRAUDES - CORF",
            center_style,
        )

        table = Table([[left_cell, center_cell, right_cell]], colWidths=[30 * mm, 118 * mm, 30 * mm])
        table.setStyle(
            TableStyle(
                [
                    ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                    ("ALIGN", (0, 0), (0, 0), "LEFT"),
                    ("ALIGN", (1, 0), (1, 0), "CENTER"),
                    ("ALIGN", (2, 0), (2, 0), "RIGHT"),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
                    ("LINEBELOW", (0, 0), (-1, 0), 0.7, colors.HexColor("#444444")),
                ]
            )
        )
        return table

    def _find_question_label(self, questions, qid):
        for q in questions:
            if q.get("id") == qid:
                return q.get("titulo")
        return qid

    def _find_question(self, questions, qid):
        for q in questions:
            if q.get("id") == qid:
                return q
        return None

    def _build_court_judge_line(self, seizure_record: SeizureRecord):
        court = seizure_record.issuing_court or ""
        judge = seizure_record.judge_name or ""
        if court and judge:
            return f"{court} - {judge}"
        return court or judge or "-"

    def _fmt_bool_answer(self, value):
        if value is None:
            return "-"
        return "SIM" if value else "NÃO"

    def _build_legal_checklist_table(self, seizure_record: SeizureRecord):
        rows = [
            [
                "Houve necessidade de arrombamento de porta/ingresso forçado por desobediência de morador/ocupante, "
                "nos termos do art. 245 do Código de Processo Penal.",
                self._fmt_bool_answer(seizure_record.forced_entry_required),
                seizure_record.forced_entry_notes or "-",
            ],
            [
                (
                    "Foi necessário emprego de força contra coisas no interior do imóvel por recalcitrância/oposição "
                    "durante o cumprimento, na forma do art. 245 do Código de Processo Penal."
                ),
                self._fmt_bool_answer(seizure_record.force_against_property_required),
                seizure_record.force_against_property_notes or "-",
            ],
            [
                (
                    "Morador/ocupante estava ausente no momento da diligência, exigindo providências de cumprimento e "
                    "registro na forma legal aplicável (art. 245 do Código de Processo Penal)."
                ),
                self._fmt_bool_answer(seizure_record.resident_absent),
                seizure_record.resident_absent_notes or "-",
            ],
        ]

        table = Table(
            [["Item legal", "Resposta", "Observacoes"]] + rows,
            colWidths=[118 * mm, 18 * mm, 36 * mm],
        )
        table.setStyle(
            TableStyle(
                [
                    ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#2D2D2D")),
                    ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#EFE7D3")),
                    ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                    ("FONTSIZE", (0, 0), (-1, -1), 8),
                    ("VALIGN", (0, 0), (-1, -1), "TOP"),
                    ("LEFTPADDING", (0, 0), (-1, -1), 4),
                    ("RIGHTPADDING", (0, 0), (-1, -1), 4),
                    ("TOPPADDING", (0, 0), (-1, -1), 3),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
                ]
            )
        )
        return table

    def _build_officers_table(self, seizure_record: SeizureRecord):
        officers = seizure_record.officers_json or []
        if not officers:
            return Paragraph("Sem policiais participantes informados.", getSampleStyleSheet()["BodyText"])

        rows = [["Nome", "Matricula"]]
        for officer in officers:
            rows.append([
                str(officer.get("name") or "-"),
                str(officer.get("registration_number") or "-"),
            ])

        table = Table(rows, colWidths=[125 * mm, 47 * mm])
        table.setStyle(
            TableStyle(
                [
                    ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#2D2D2D")),
                    ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#EFE7D3")),
                    ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                    ("FONTSIZE", (0, 0), (-1, -1), 8),
                    ("VALIGN", (0, 0), (-1, -1), "TOP"),
                    ("LEFTPADDING", (0, 0), (-1, -1), 4),
                    ("RIGHTPADDING", (0, 0), (-1, -1), 4),
                    ("TOPPADDING", (0, 0), (-1, -1), 3),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
                ]
            )
        )
        return table

    def _two_column_table(self, rows):
        data = []
        for label, value in rows:
            data.append(
                [
                    Paragraph(f"<b>{label}</b>", getSampleStyleSheet()["BodyText"]),
                    Paragraph(str(value or "-"), getSampleStyleSheet()["BodyText"]),
                ]
            )

        table = Table(data, colWidths=[48 * mm, 124 * mm])
        table.setStyle(
            TableStyle(
                [
                    ("BACKGROUND", (0, 0), (-1, -1), colors.white),
                    ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#2D2D2D")),
                    ("VALIGN", (0, 0), (-1, -1), "TOP"),
                    ("LEFTPADDING", (0, 0), (-1, -1), 4),
                    ("RIGHTPADDING", (0, 0), (-1, -1), 4),
                    ("TOPPADDING", (0, 0), (-1, -1), 3),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
                ]
            )
        )
        return table

    def _format_user_name(self, user):
        if user is None:
            return "-"
        return user.get_full_name() or user.username or "-"

    def _format_registration(self, user):
        if user is None:
            return "-"
        return user.registration_number or "-"

    def _format_user_signature(self, user):
        if user is None:
            return "-\nMATRICULA: -"
        return f"{self._format_user_name(user)}\nMATRICULA: {self._format_registration(user)}"

    def _join_address_parts(self, parts):
        cleaned = [str(p).strip() for p in parts if p]
        return ", ".join(cleaned) if cleaned else "-"

    def _build_operation_address(self, seizure_record: SeizureRecord):
        operation = seizure_record.operation
        if operation.address:
            return operation.address
        return self._join_address_parts(
            [
                operation.street,
                operation.number,
                operation.complement,
                operation.neighborhood,
                operation.city,
                operation.state,
                operation.cep,
            ]
        )

    def _build_suspect_address(self, seizure_record: SeizureRecord):
        suspect = seizure_record.suspect
        if suspect is None:
            return "-"
        return self._join_address_parts(
            [
                suspect.street,
                suspect.number,
                suspect.complement,
                suspect.neighborhood,
                suspect.city,
                suspect.state,
                suspect.cep,
            ]
        )
