from io import BytesIO

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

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
            Paragraph("PCDF - Auto de Apreensao", title_style),
            Spacer(1, 6 * mm),
            Paragraph("Dados da operacao", section_style),
            self._two_column_table([
                ["Operacao", seizure_record.operation.name],
                ["Data", seizure_record.operation.date.strftime("%d/%m/%Y")],
                ["Endereco", seizure_record.operation.address],
                ["Status", seizure_record.get_status_display()],
            ]),
            Spacer(1, 4 * mm),
            Paragraph("Suspeito / Alvo", section_style),
            self._two_column_table([
                ["Nome", seizure_record.suspect.full_name if seizure_record.suspect else ""],
                ["Apelido", seizure_record.suspect.nickname if seizure_record.suspect else ""],
                ["Documento", seizure_record.suspect.document_number if seizure_record.suspect else ""],
                ["Endereco de apreensao", seizure_record.suspect.apprehension_address if seizure_record.suspect else seizure_record.location_address],
            ]),
            Spacer(1, 4 * mm),
            Paragraph("Item principal", section_style),
            self._two_column_table([
                ["Titulo", seizure_record.title],
                ["Categoria", seizure_record.category.name],
                ["Local", seizure_record.location_address],
                ["Narrativa", seizure_record.narrative or ""],
            ]),
            Spacer(1, 4 * mm),
            Paragraph("Campos dinamicos", section_style),
            self._json_table(seizure_record.dynamic_fields),
            Spacer(1, 4 * mm),
            Paragraph("Itens vinculados", section_style),
            self._items_table(seizure_record),
        ]

        document.build(story)
        pdf_bytes = buffer.getvalue()
        buffer.close()
        return pdf_bytes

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

    def _json_table(self, payload):
        if not payload:
            return Paragraph("Nenhum campo adicional informado.", getSampleStyleSheet()["BodyText"])
        rows = [[Paragraph(f"<b>{key}</b>", getSampleStyleSheet()["BodyText"]), Paragraph(str(value), getSampleStyleSheet()["BodyText"])] for key, value in payload.items()]
        table = Table(rows, colWidths=[52 * mm, 120 * mm])
        table.setStyle(TableStyle([("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#2D2D2D"))]))
        return table

    def _items_table(self, seizure_record):
        items = list(seizure_record.items.all())
        if not items:
            return Paragraph("Nenhum item vinculado.", getSampleStyleSheet()["BodyText"])

        rows = [["Item", "Categoria", "Qtde", "Dados"]]
        for item in items:
            rows.append([
                item.name,
                item.category.name,
                str(item.quantity),
                ", ".join(f"{key}: {value}" for key, value in item.dynamic_data.items()) if item.dynamic_data else "-",
            ])

        table = Table(rows, colWidths=[42 * mm, 40 * mm, 18 * mm, 70 * mm], repeatRows=1)
        table.setStyle(
            TableStyle(
                [
                    ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#BEA55A")),
                    ("TEXTCOLOR", (0, 0), (-1, 0), colors.black),
                    ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#2D2D2D")),
                    ("VALIGN", (0, 0), (-1, -1), "TOP"),
                ]
            )
        )
        return table
