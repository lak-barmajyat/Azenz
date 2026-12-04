from __future__ import annotations

from datetime import date, datetime
from decimal import Decimal
from pathlib import Path
from typing import Any
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_RIGHT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import PageBreak, Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

NAVY = colors.HexColor("#12304A")
LIGHT = colors.HexColor("#EEF2F5")
MUTED = colors.HexColor("#5F6B76")


def _text(value: Any) -> str:
    return escape(str(value or ""))


def _money(value: Any) -> str:
    amount = Decimal(str(value or 0)).quantize(Decimal("0.01"))
    return f"{amount:,.2f}".replace(",", " ").replace(".", ",") + " MAD"


def _date(value: Any) -> str:
    if isinstance(value, datetime):
        value = value.date()
    if isinstance(value, date):
        return value.strftime("%d/%m/%Y")
    try:
        return date.fromisoformat(str(value)).strftime("%d/%m/%Y")
    except ValueError:
        return str(value or "")


def _footer(canvas: Any, document: Any) -> None:
    canvas.saveState()
    width, _ = A4
    canvas.setStrokeColor(colors.HexColor("#D5DCE2"))
    canvas.line(18 * mm, 13 * mm, width - 18 * mm, 13 * mm)
    canvas.setFillColor(MUTED)
    canvas.setFont("Helvetica", 8)
    canvas.drawString(18 * mm, 8 * mm, "AZENZ")
    canvas.drawRightString(width - 18 * mm, 8 * mm, f"Page {document.page}")
    canvas.restoreState()


def render_payments(destination: Path, payments: list[dict[str, Any]]) -> Path:
    if not payments:
        raise ValueError("At least one payment is required")
    destination.parent.mkdir(parents=True, exist_ok=True)
    pdf = SimpleDocTemplate(
        str(destination),
        pagesize=A4,
        rightMargin=18 * mm,
        leftMargin=18 * mm,
        topMargin=16 * mm,
        bottomMargin=20 * mm,
        title="Règlements",
        author="Azenz",
    )
    styles = getSampleStyleSheet()
    title = ParagraphStyle(
        "PaymentTitle", parent=styles["Title"], textColor=NAVY, fontSize=18, leading=22
    )
    normal = ParagraphStyle("PaymentText", parent=styles["Normal"], fontSize=9, leading=12)
    label = ParagraphStyle(
        "PaymentLabel", parent=normal, fontName="Helvetica-Bold", textColor=MUTED
    )
    amount = ParagraphStyle("PaymentAmount", parent=normal, alignment=TA_RIGHT)
    header = ParagraphStyle(
        "PaymentHeader",
        parent=normal,
        fontName="Helvetica-Bold",
        textColor=colors.white,
        alignment=TA_CENTER,
        fontSize=8,
    )
    story: list[Any] = []
    for index, payment in enumerate(payments):
        if index:
            story.append(PageBreak())
        story.append(Paragraph(f"Règlement {_text(payment['code'])}", title))
        story.append(Spacer(1, 4 * mm))
        details = [
            [Paragraph("Date", label), Paragraph(_date(payment["date"]), normal)],
            [Paragraph("Tiers", label), Paragraph(_text(payment["tier"]), normal)],
            [Paragraph("Code tiers", label), Paragraph(_text(payment["tierCode"]), normal)],
            [Paragraph("Mode", label), Paragraph(_text(payment["mode"]), normal)],
            [Paragraph("Statut", label), Paragraph(_text(payment["status"]), normal)],
            [Paragraph("Référence", label), Paragraph(_text(payment["reference"]), normal)],
        ]
        table = Table(details, colWidths=[38 * mm, 137 * mm])
        table.setStyle(
            TableStyle(
                [
                    ("BACKGROUND", (0, 0), (0, -1), LIGHT),
                    ("BOX", (0, 0), (-1, -1), 0.5, colors.HexColor("#D5DCE2")),
                    ("INNERGRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#D5DCE2")),
                    ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                    ("LEFTPADDING", (0, 0), (-1, -1), 7),
                    ("RIGHTPADDING", (0, 0), (-1, -1), 7),
                    ("TOPPADDING", (0, 0), (-1, -1), 6),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
                ]
            )
        )
        story.append(table)
        story.append(Spacer(1, 6 * mm))
        story.append(Paragraph("Documents affectés", label))
        allocations = payment.get("allocations", [])
        if allocations:
            allocation_data = [
                [
                    Paragraph("Document", header),
                    Paragraph("Type", header),
                    Paragraph("Date", header),
                    Paragraph("Total TTC", header),
                    Paragraph("Affecté", header),
                ]
            ]
            allocation_data.extend(
                [
                    Paragraph(_text(allocation["documentCode"]), normal),
                    Paragraph(_text(allocation["documentType"]), normal),
                    Paragraph(_date(allocation["date"]), normal),
                    Paragraph(_money(allocation["documentTotal"]), amount),
                    Paragraph(_money(allocation["amount"]), amount),
                ]
                for allocation in allocations
            )
            allocation_table = Table(
                allocation_data,
                colWidths=[32 * mm, 48 * mm, 27 * mm, 34 * mm, 34 * mm],
                repeatRows=1,
            )
            allocation_table.setStyle(
                TableStyle(
                    [
                        ("BACKGROUND", (0, 0), (-1, 0), NAVY),
                        ("BOX", (0, 0), (-1, -1), 0.5, colors.HexColor("#D5DCE2")),
                        ("INNERGRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#D5DCE2")),
                        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                        ("LEFTPADDING", (0, 0), (-1, -1), 5),
                        ("RIGHTPADDING", (0, 0), (-1, -1), 5),
                        ("TOPPADDING", (0, 0), (-1, -1), 5),
                        ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
                    ]
                )
            )
            story.append(Spacer(1, 2 * mm))
            story.append(allocation_table)
        else:
            story.append(Paragraph("Aucun document affecté.", normal))
        story.append(Spacer(1, 6 * mm))
        totals = Table(
            [
                [Paragraph("Montant total", label), Paragraph(_money(payment["amount"]), amount)],
                [
                    Paragraph("Montant affecté", label),
                    Paragraph(_money(payment["affectedAmount"]), amount),
                ],
                [
                    Paragraph("Montant restant", label),
                    Paragraph(_money(payment["remainingAmount"]), amount),
                ],
            ],
            colWidths=[80 * mm, 50 * mm],
            hAlign="RIGHT",
        )
        totals.setStyle(
            TableStyle(
                [
                    ("BOX", (0, 0), (-1, -1), 0.7, NAVY),
                    ("INNERGRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#D5DCE2")),
                    ("BACKGROUND", (0, -1), (-1, -1), LIGHT),
                    ("LEFTPADDING", (0, 0), (-1, -1), 7),
                    ("RIGHTPADDING", (0, 0), (-1, -1), 7),
                    ("TOPPADDING", (0, 0), (-1, -1), 6),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
                ]
            )
        )
        story.append(totals)
        if payment["comment"]:
            story.append(Spacer(1, 6 * mm))
            story.append(Paragraph("Description", label))
            story.append(Paragraph(_text(payment["comment"]), normal))
    pdf.build(story, onFirstPage=_footer, onLaterPages=_footer)
    return destination
