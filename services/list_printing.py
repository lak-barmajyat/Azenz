"""Reusable PDF rendering for the current contents of list tables."""

from __future__ import annotations

from datetime import datetime
from pathlib import Path
from typing import Any
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_LEFT, TA_RIGHT
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

NAVY = colors.HexColor("#12304A")
LIGHT = colors.HexColor("#EEF2F5")
MUTED = colors.HexColor("#5F6B76")
PAGE_SIZE = landscape(A4)


def _text(value: Any) -> str:
    normalized = str(value if value is not None else "").replace("\u202f", " ")
    return escape(normalized.replace("\u00a0", " "))


def _footer(canvas: Any, document: Any) -> None:
    canvas.saveState()
    width, _ = PAGE_SIZE
    canvas.setStrokeColor(colors.HexColor("#D5DCE2"))
    canvas.line(14 * mm, 11 * mm, width - 14 * mm, 11 * mm)
    canvas.setFillColor(MUTED)
    canvas.setFont("Helvetica", 8)
    canvas.drawString(14 * mm, 6 * mm, "AZENZ")
    canvas.drawRightString(width - 14 * mm, 6 * mm, f"Page {document.page}")
    canvas.restoreState()


def _column_widths(columns: list[dict[str, Any]]) -> list[float]:
    available_width = PAGE_SIZE[0] - 28 * mm
    weights = [max(50.0, min(float(column.get("width", 140)), 300.0)) for column in columns]
    total = sum(weights)
    return [available_width * weight / total for weight in weights]


def render_list_report(
    destination: Path,
    title: str,
    columns: list[dict[str, Any]],
    rows: list[dict[str, Any]],
) -> Path:
    """Render the displayed columns and rows of a list table to a PDF."""
    if not columns:
        raise ValueError("At least one column is required")
    destination.parent.mkdir(parents=True, exist_ok=True)
    pdf = SimpleDocTemplate(
        str(destination),
        pagesize=PAGE_SIZE,
        rightMargin=14 * mm,
        leftMargin=14 * mm,
        topMargin=12 * mm,
        bottomMargin=17 * mm,
        title=title,
        author="Azenz",
    )
    styles = getSampleStyleSheet()
    title_style = ParagraphStyle(
        "ListTitle", parent=styles["Title"], textColor=NAVY, fontSize=17, leading=20
    )
    metadata_style = ParagraphStyle(
        "ListMetadata", parent=styles["Normal"], textColor=MUTED, fontSize=8, leading=10
    )
    header_style = ParagraphStyle(
        "ListHeader",
        parent=styles["Normal"],
        fontName="Helvetica-Bold",
        textColor=colors.white,
        fontSize=7,
        leading=9,
        alignment=TA_CENTER,
    )
    cell_styles = {
        "left": ParagraphStyle(
            "ListCellLeft", parent=styles["Normal"], fontSize=7, leading=9, alignment=TA_LEFT
        ),
        "center": ParagraphStyle(
            "ListCellCenter",
            parent=styles["Normal"],
            fontSize=7,
            leading=9,
            alignment=TA_CENTER,
        ),
        "right": ParagraphStyle(
            "ListCellRight",
            parent=styles["Normal"],
            fontSize=7,
            leading=9,
            alignment=TA_RIGHT,
        ),
    }
    table_data: list[list[Any]] = [
        [
            Paragraph(_text(column.get("title", column.get("key", ""))), header_style)
            for column in columns
        ]
    ]
    for row in rows:
        table_data.append(
            [
                Paragraph(
                    _text(row.get(str(column.get("key", "")), "")),
                    cell_styles.get(str(column.get("alignment", "left")), cell_styles["left"]),
                )
                for column in columns
            ]
        )
    if not rows:
        table_data.append([Paragraph("Aucune donnée affichée.", cell_styles["center"])])

    table = Table(
        table_data,
        colWidths=_column_widths(columns),
        repeatRows=1,
        hAlign="LEFT",
    )
    table_commands: list[tuple[Any, ...]] = [
        ("BACKGROUND", (0, 0), (-1, 0), NAVY),
        ("BOX", (0, 0), (-1, -1), 0.5, colors.HexColor("#D5DCE2")),
        ("INNERGRID", (0, 0), (-1, -1), 0.35, colors.HexColor("#D5DCE2")),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("LEFTPADDING", (0, 0), (-1, -1), 4),
        ("RIGHTPADDING", (0, 0), (-1, -1), 4),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]
    if not rows:
        table_commands.append(("SPAN", (0, 1), (-1, 1)))
    for row_index in range(2, len(table_data), 2):
        table_commands.append(("BACKGROUND", (0, row_index), (-1, row_index), LIGHT))
    table.setStyle(TableStyle(table_commands))

    generated_at = datetime.now().strftime("%d/%m/%Y %H:%M")
    story = [
        Paragraph(_text(title), title_style),
        Paragraph(f"{len(rows)} ligne(s) affichée(s) • Généré le {generated_at}", metadata_style),
        Spacer(1, 4 * mm),
        table,
    ]
    pdf.build(story, onFirstPage=_footer, onLaterPages=_footer)
    return destination
