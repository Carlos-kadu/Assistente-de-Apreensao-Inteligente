from io import BytesIO

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle, Image as RLImage
from django.conf import settings
import os

from apps.custody.models import SeizureRecord


class SeizurePdfBuilder:
    def build(self, seizure_record: SeizureRecord) -> bytes:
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
            Paragraph("PCDF - Auto de Apreensão", title_style),
            Spacer(1, 6 * mm),
            Paragraph("Dados da Operação", section_style),
            self._two_column_table([
                ["Operação", seizure_record.operation.name],
                ["Data do Auto", seizure_record.created_at.strftime("%d/%m/%Y %H:%M")],
                ["Relator", seizure_record.creator_name or "-"],
                ["Status", seizure_record.get_status_display()],
            ]),
            Spacer(1, 4 * mm),
            Paragraph("Alvo / Vinculado", section_style),
            self._two_column_table([
                ["Nome/Razão Social", (seizure_record.suspect.name if seizure_record.suspect else "NÃO IDENTIFICADO").upper()],
                ["CPF/CNPJ", seizure_record.suspect.cpf if seizure_record.suspect else "-"],
            ]),
            Spacer(1, 6 * mm),
            Paragraph("Conteúdo do Auto", section_style),
        ]

        items = list(seizure_record.items.select_related("form_template").prefetch_related("attachments"))
        if not items:
            story.append(Paragraph("Nenhum item vinculado.", body_style))
        else:
            for index, item in enumerate(items, start=1):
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
                        except Exception:
                            continue
                    if row:
                        img_data.append(row)

                    if img_data:
                        story.append(Table(img_data, colWidths=[42 * mm] * 4))

                story.append(Spacer(1, 2 * mm))

        document.build(story)
        pdf_bytes = buffer.getvalue()
        buffer.close()
        return pdf_bytes

    def _find_question_label(self, questions, qid):
        for q in questions:
            if q.get("id") == qid:
                return q.get("titulo")
        return qid

    def _two_column_table(self, rows):
        data = []
        for label, value in rows:
            data.append([Paragraph(f"<b>{label}</b>", getSampleStyleSheet()["BodyText"]), Paragraph(str(value or "-"), getSampleStyleSheet()["BodyText"])])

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

