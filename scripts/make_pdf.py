#!/usr/bin/env python3
import argparse
from pathlib import Path
from datetime import datetime
import re
from typing import List, Tuple
import urllib.request

HAS_REPORTLAB = True
try:
    from reportlab.lib.pagesizes import A4
    from reportlab.lib.units import cm
    from reportlab.lib import colors
    from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, HRFlowable
    from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
    from reportlab.pdfbase import pdfmetrics
    from reportlab.pdfbase.ttfonts import TTFont
except Exception:
    HAS_REPORTLAB = False

HAS_FPDF = True
try:
    from fpdf import FPDF
except Exception:
    HAS_FPDF = False


def read_input(input_file: str | None, input_text: str | None) -> str:
    if input_file:
        return Path(input_file).read_text(encoding="utf-8")
    if input_text is not None:
        return input_text
    raise ValueError("Debes pasar --input-file o --input-text")


def normalize_text(text: str) -> str:
    lines = []
    for raw in text.splitlines():
        line = raw.replace("\t", "    ")
        line = re.sub(r"\s+", " ", line).strip()
        lines.append(line)
    return "\n".join(lines)


def split_markdown_row(line: str) -> List[str]:
    raw_cells = [cell.strip() for cell in line.strip().split("|")]
    if raw_cells and raw_cells[0] == "":
        raw_cells = raw_cells[1:]
    if raw_cells and raw_cells[-1] == "":
        raw_cells = raw_cells[:-1]
    return raw_cells


def is_markdown_separator_line(line: str) -> bool:
    line = line.strip()
    if "|" not in line:
        return False
    cells = split_markdown_row(line)
    if not cells:
        return False
    for cell in cells:
        token = cell.replace("-", "").replace(":", "").strip()
        if token != "":
            return False
    return True


def parse_markdown_table(lines: List[str], start_idx: int) -> Tuple[List[List[str]] | None, int]:
    if start_idx + 1 >= len(lines):
        return None, start_idx

    header = lines[start_idx].strip()
    sep = lines[start_idx + 1].strip()

    if "|" not in header or not is_markdown_separator_line(sep):
        return None, start_idx

    rows: List[List[str]] = []
    header_cells = split_markdown_row(header)
    if not header_cells:
        return None, start_idx
    rows.append(header_cells)

    idx = start_idx + 2
    while idx < len(lines):
        row_line = lines[idx].strip()
        if not row_line:
            break
        if "|" not in row_line:
            break
        if is_markdown_separator_line(row_line):
            idx += 1
            continue
        cells = split_markdown_row(row_line)
        if not cells:
            break
        if len(cells) < len(header_cells):
            cells += [""] * (len(header_cells) - len(cells))
        elif len(cells) > len(header_cells):
            cells = cells[: len(header_cells)]
        rows.append(cells)
        idx += 1

    if len(rows) < 2:
        return None, start_idx

    return rows, idx - 1


def escape_html(text: str) -> str:
    return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


EMOJI_WORD_MAP = {
    "📊": "[grafico]",
    "💭": "[opinion]",
    "✅": "[ok]",
    "⚠️": "[aviso]",
    "⚠": "[aviso]",
    "🐱": "[gato]",
    "🤖": "[ia]",
    "🇺🇸": "EE. UU.",
    "🇪🇸": "Espana",
}

EMOJI_KEYS_SORTED = sorted(EMOJI_WORD_MAP.keys(), key=len, reverse=True)


def contains_emoji(text: str) -> bool:
    return bool(re.search(r"[\U0001F300-\U0001FAFF\u2600-\u27BF]", text))


def replace_emojis_with_words(text: str) -> str:
    value = text
    for source, target in EMOJI_WORD_MAP.items():
        value = value.replace(source, target)
    return value


def workspace_fonts_dir() -> Path:
    return Path(__file__).resolve().parent.parent / ".fonts"


def ensure_font(path: Path, url: str) -> bool:
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        if not path.exists() or path.stat().st_size < 10000:
            urllib.request.urlretrieve(url, str(path))
        return True
    except Exception:
        return False


def register_branded_fonts() -> tuple[str, str, str | None]:
    regular_name = "Helvetica"
    bold_name = "Helvetica-Bold"
    emoji_name = None

    fonts_dir = workspace_fonts_dir()
    regular_path = fonts_dir / "NotoSans-Regular.ttf"
    bold_path = fonts_dir / "NotoSans-Bold.ttf"
    emoji_path = fonts_dir / "NotoEmoji-Variable.ttf"

    reg_ok = ensure_font(
        regular_path,
        "https://github.com/notofonts/noto-fonts/raw/main/hinted/ttf/NotoSans/NotoSans-Regular.ttf",
    )
    bold_ok = ensure_font(
        bold_path,
        "https://github.com/notofonts/noto-fonts/raw/main/hinted/ttf/NotoSans/NotoSans-Bold.ttf",
    )
    emoji_ok = ensure_font(
        emoji_path,
        "https://github.com/google/fonts/raw/main/ofl/notoemoji/NotoEmoji%5Bwght%5D.ttf",
    )

    try:
        if reg_ok:
            pdfmetrics.registerFont(TTFont("CocoSans", str(regular_path)))
            regular_name = "CocoSans"
        if bold_ok:
            pdfmetrics.registerFont(TTFont("CocoSans-Bold", str(bold_path)))
            bold_name = "CocoSans-Bold"
    except Exception:
        regular_name = "Helvetica"
        bold_name = "Helvetica-Bold"

    try:
        if emoji_ok:
            pdfmetrics.registerFont(TTFont("CocoEmoji", str(emoji_path)))
            emoji_name = "CocoEmoji"
    except Exception:
        emoji_name = None

    return regular_name, bold_name, emoji_name


def rich_text_with_emoji_font(text: str, emoji_font: str | None) -> str:
    if not emoji_font:
        return escape_html(replace_emojis_with_words(text))

    parts: list[str] = []
    idx = 0

    while idx < len(text):
        matched = False

        for emoji in EMOJI_KEYS_SORTED:
            if text.startswith(emoji, idx):
                parts.append(f"<font name='{emoji_font}'>{escape_html(emoji)}</font>")
                idx += len(emoji)
                matched = True
                break

        if matched:
            continue

        ch = text[idx]
        if contains_emoji(ch):
            parts.append(f"<font name='{emoji_font}'>{escape_html(ch)}</font>")
        else:
            parts.append(escape_html(ch))
        idx += 1

    return "".join(parts)


def to_pdf_safe_text(text: str) -> str:
    replacements = {
        "•": "-",
        "■": "-",
        "–": "-",
        "—": "-",
        "“": '"',
        "”": '"',
        "’": "'",
    }
    value = text
    for source, target in replacements.items():
        value = value.replace(source, target)
    return value


def on_page(canvas, doc) -> None:
    canvas.saveState()
    theme = getattr(doc, "_theme", "clean")

    if theme == "branded":
        x0 = doc.leftMargin
        y0 = A4[1] - 1.35 * cm
        w = A4[0] - doc.leftMargin - doc.rightMargin
        h = 0.45 * cm
        steps = 24

        c1 = colors.HexColor("#667EEA")
        c2 = colors.HexColor("#764BA2")

        for i in range(steps):
            ratio = i / max(steps - 1, 1)
            r = c1.red + (c2.red - c1.red) * ratio
            g = c1.green + (c2.green - c1.green) * ratio
            b = c1.blue + (c2.blue - c1.blue) * ratio
            canvas.setFillColorRGB(r, g, b)
            canvas.rect(x0 + (w / steps) * i, y0, w / steps + 0.5, h, stroke=0, fill=1)

    canvas.setFont("Helvetica", 8)
    canvas.setFillColorRGB(0.45, 0.45, 0.45)
    canvas.drawString(doc.leftMargin, 0.8 * cm, "Generado por Cocobot")
    canvas.drawRightString(A4[0] - doc.rightMargin, 0.8 * cm, f"Página {canvas.getPageNumber()}")
    canvas.restoreState()


def extract_stat(line: str) -> Tuple[str, str] | None:
    # Ejemplos válidos:
    # "605,000 personas deportadas"
    # "+31% Deuda nacional"
    # "7-8 millones deportados"
    # "€1.2B gasto estimado"
    # "$250M presupuesto"
    text = line.strip()

    patterns = [
        r"^([+\-]?\d[\d\.,]*(?:\s*%)?)(?:\s+(.+))?$",
        r"^([+\-]?\d[\d\.,]*\s*[-–]\s*[+\-]?\d[\d\.,]*(?:\s*%)?)(?:\s+(.+))?$",
        r"^([€$£]\s*[+\-]?\d[\d\.,]*(?:\s*[kKmMbBtT])?)(?:\s+(.+))?$",
        r"^([+\-]?\d[\d\.,]*(?:\s*[kKmMbBtT])\s*(?:€|\$|£)?)(?:\s+(.+))?$",
    ]

    m = None
    for pat in patterns:
        m = re.match(pat, text)
        if m:
            break

    if not m:
        return None

    value = re.sub(r"\s+", " ", m.group(1)).strip()
    label = (m.group(2) or "Métrica").strip()

    # Extender valor con unidad textual inmediata si aplica
    if label:
        unit_match = re.match(
            r"^(millones?|millón|miles?|personas?|usuarios?|votos?|deportados?|deuda|euros?|dólares?|usd|eur|años?|meses?)\b\s*(.*)$",
            label,
            flags=re.IGNORECASE,
        )
        if unit_match:
            value = f"{value} {unit_match.group(1)}".strip()
            label = unit_match.group(2).strip() or "Métrica"

    if len(label) > 90:
        return None
    return value, label


def add_stat_card(story, value: str, label: str, theme: str, emoji_font: str | None) -> None:
    if theme == "branded":
        bg = colors.HexColor("#EEF2FF")
        value_color = colors.HexColor("#5B21B6")
        label_color = colors.HexColor("#374151")
        border = colors.HexColor("#C7D2FE")
    else:
        bg = colors.HexColor("#F7FAFC")
        value_color = colors.HexColor("#1F4E79")
        label_color = colors.HexColor("#4A5568")
        border = colors.HexColor("#CBD5E0")

    value_para = Paragraph(
        rich_text_with_emoji_font(to_pdf_safe_text(value), emoji_font),
        ParagraphStyle(
            "StatValue",
            fontName="Helvetica-Bold",
            fontSize=20,
            leading=22,
            textColor=value_color,
        ),
    )
    label_para = Paragraph(
        rich_text_with_emoji_font(to_pdf_safe_text(label), emoji_font),
        ParagraphStyle(
            "StatLabel",
            fontName="Helvetica",
            fontSize=10,
            leading=12,
            textColor=label_color,
        ),
    )

    card = Table([[value_para], [label_para]], colWidths=[A4[0] - (4 * cm)])
    card.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, -1), bg),
                ("BOX", (0, 0), (-1, -1), 0.8, border),
                ("LEFTPADDING", (0, 0), (-1, -1), 10),
                ("RIGHTPADDING", (0, 0), (-1, -1), 10),
                ("TOPPADDING", (0, 0), (-1, 0), 8),
                ("BOTTOMPADDING", (0, 0), (-1, 0), 2),
                ("TOPPADDING", (0, 1), (-1, 1), 0),
                ("BOTTOMPADDING", (0, 1), (-1, 1), 8),
            ]
        )
    )
    story.append(card)
    story.append(Spacer(1, 8))


def section_palette(section_title: str, theme: str):
    if theme != "branded":
        return {
            "bg": colors.HexColor("#E8F1FA"),
            "fg": colors.HexColor("#1F4E79"),
            "border": colors.HexColor("#BFD3E6"),
        }

    low = section_title.lower()
    if "trump" in low:
        return {"bg": colors.HexColor("#FFE5E8"), "fg": colors.HexColor("#9B1C31"), "border": colors.HexColor("#F8B4C0")}
    if "vox" in low:
        return {"bg": colors.HexColor("#E8F9F5"), "fg": colors.HexColor("#0F766E"), "border": colors.HexColor("#99F6E4")}
    if "compar" in low:
        return {"bg": colors.HexColor("#EEF2FF"), "fg": colors.HexColor("#4338CA"), "border": colors.HexColor("#C7D2FE")}
    if "conclus" in low:
        return {"bg": colors.HexColor("#FEF3C7"), "fg": colors.HexColor("#92400E"), "border": colors.HexColor("#FCD34D")}
    if "cocobot" in low or "opin" in low:
        return {"bg": colors.HexColor("#F3E8FF"), "fg": colors.HexColor("#7E22CE"), "border": colors.HexColor("#D8B4FE")}
    return {"bg": colors.HexColor("#F4F1FF"), "fg": colors.HexColor("#4C1D95"), "border": colors.HexColor("#DDD6FE")}


def add_section_card(story, title: str, theme: str, emoji_font: str | None) -> None:
    pal = section_palette(title, theme)
    card_text = Paragraph(
        f"<b>{rich_text_with_emoji_font(to_pdf_safe_text(title), emoji_font)}</b>",
        ParagraphStyle(
            "SectionCardText",
            fontName="Helvetica-Bold",
            fontSize=12,
            leading=15,
            textColor=pal["fg"],
            spaceAfter=0,
        ),
    )
    card = Table([[card_text]], colWidths=[A4[0] - (4 * cm)])
    card.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, -1), pal["bg"]),
                ("BOX", (0, 0), (-1, -1), 0.8, pal["border"]),
                ("LEFTPADDING", (0, 0), (-1, -1), 8),
                ("RIGHTPADDING", (0, 0), (-1, -1), 8),
                ("TOPPADDING", (0, 0), (-1, -1), 6),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
            ]
        )
    )
    story.append(card)
    story.append(Spacer(1, 6))


def build_pdf_reportlab(content: str, output: str, title: str | None, theme: str, stats: str) -> None:
    out = Path(output)
    out.parent.mkdir(parents=True, exist_ok=True)

    doc = SimpleDocTemplate(
        str(out),
        pagesize=A4,
        rightMargin=2 * cm,
        leftMargin=2 * cm,
        topMargin=2 * cm,
        bottomMargin=2 * cm,
    )
    doc._theme = theme

    styles = getSampleStyleSheet()
    regular_font, bold_font, emoji_font = register_branded_fonts()

    if theme == "branded":
        brand = colors.HexColor("#667EEA")
        brand_2 = colors.HexColor("#764BA2")
        accent = colors.HexColor("#F4F1FF")
        body_text = colors.HexColor("#2D3748")
    else:
        brand = colors.HexColor("#1F4E79")
        brand_2 = colors.HexColor("#2B6CB0")
        accent = colors.HexColor("#E8F1FA")
        body_text = colors.HexColor("#222222")

    title_style = ParagraphStyle(
        "CustomTitle",
        parent=styles["Heading1"],
        fontName=bold_font,
        fontSize=24,
        leading=28,
        textColor=brand,
        spaceAfter=10,
    )

    subtitle_style = ParagraphStyle(
        "SubTitle",
        parent=styles["Normal"],
        fontName=regular_font,
        fontSize=10,
        leading=13,
        textColor=colors.HexColor("#5A5A5A"),
        spaceAfter=10,
    )

    heading_style = ParagraphStyle(
        "Heading",
        parent=styles["Heading2"],
        fontName=bold_font,
        fontSize=13,
        leading=16,
        textColor=brand,
        spaceBefore=8,
        spaceAfter=6,
    )

    body_style = ParagraphStyle(
        "Body",
        parent=styles["Normal"],
        fontName=regular_font,
        fontSize=11,
        leading=16,
        textColor=body_text,
        spaceAfter=4,
    )

    bullet_style = ParagraphStyle(
        "Bullet",
        parent=body_style,
        leftIndent=12,
        bulletIndent=2,
        spaceAfter=2,
    )

    story = []
    doc_title = title or "Documento"
    doc_title_safe = to_pdf_safe_text(doc_title)

    # Cabecera / portada ligera
    story.append(Paragraph(rich_text_with_emoji_font(doc_title_safe, emoji_font), title_style))
    story.append(Paragraph("Documento generado automáticamente", subtitle_style))
    story.append(HRFlowable(width="100%", thickness=1.2, color=brand_2, spaceBefore=2, spaceAfter=10))

    metadata_table = Table(
        [
            ["Fecha", datetime.now().strftime("%d/%m/%Y %H:%M")],
            ["Origen", "Cocobot"],
            ["Formato", "PDF"],
        ],
        colWidths=[3.2 * cm, 10.8 * cm],
    )
    metadata_table.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, -1), accent),
                ("TEXTCOLOR", (0, 0), (0, -1), brand),
                ("FONTNAME", (0, 0), (0, -1), "Helvetica-Bold"),
                ("FONTNAME", (1, 0), (1, -1), "Helvetica"),
                ("FONTSIZE", (0, 0), (-1, -1), 9),
                ("GRID", (0, 0), (-1, -1), 0.25, colors.HexColor("#BFD3E6")),
                ("LEFTPADDING", (0, 0), (-1, -1), 6),
                ("RIGHTPADDING", (0, 0), (-1, -1), 6),
                ("TOPPADDING", (0, 0), (-1, -1), 4),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
            ]
        )
    )
    story.append(metadata_table)
    story.append(Spacer(1, 12))

    # Sección principal
    story.append(Paragraph("Contenido", heading_style))

    lines = content.splitlines()
    idx = 0
    while idx < len(lines):
        line = normalize_text(lines[idx]).strip()
        if not line:
            story.append(Spacer(1, 6))
            idx += 1
            continue

        table_rows, last_idx = parse_markdown_table(lines, idx)
        if table_rows:
            col_count = len(table_rows[0])
            col_width = (A4[0] - doc.leftMargin - doc.rightMargin) / col_count
            table_data = []
            for row in table_rows:
                table_data.append([Paragraph(rich_text_with_emoji_font(to_pdf_safe_text(cell), emoji_font), body_style) for cell in row])

            md_table = Table(table_data, colWidths=[col_width] * col_count, repeatRows=1)
            md_table.setStyle(
                TableStyle(
                    [
                        ("BACKGROUND", (0, 0), (-1, 0), brand),
                        ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                        ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                        ("BACKGROUND", (0, 1), (-1, -1), colors.white),
                        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, accent]),
                        ("GRID", (0, 0), (-1, -1), 0.3, colors.HexColor("#CBD5E0")),
                        ("VALIGN", (0, 0), (-1, -1), "TOP"),
                        ("LEFTPADDING", (0, 0), (-1, -1), 6),
                        ("RIGHTPADDING", (0, 0), (-1, -1), 6),
                        ("TOPPADDING", (0, 0), (-1, -1), 5),
                        ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
                    ]
                )
            )
            story.append(md_table)
            story.append(Spacer(1, 10))
            idx = last_idx + 1
            continue

        line_safe = to_pdf_safe_text(line)

        stat = extract_stat(line_safe)
        if stats == "on" and stat and not line_safe.startswith("#"):
            value, label = stat
            add_stat_card(story, value=value, label=label, theme=theme, emoji_font=emoji_font)
            idx += 1
            continue

        safe = rich_text_with_emoji_font(line_safe, emoji_font)

        # Detectar encabezados markdown simples
        if line_safe.startswith("### "):
            add_section_card(story, line_safe[4:], theme, emoji_font)
            idx += 1
            continue
        if line_safe.startswith("## "):
            add_section_card(story, line_safe[3:], theme, emoji_font)
            idx += 1
            continue
        if line_safe.startswith("# "):
            add_section_card(story, line_safe[2:], theme, emoji_font)
            idx += 1
            continue

        # Detectar bullets
        if safe.startswith("- ") or safe.startswith("• "):
            story.append(Paragraph(safe[2:].strip(), bullet_style, bulletText="•"))
            idx += 1
            continue

        numbered = re.match(r"^(\d+)[\)\.]\s+(.*)$", safe)
        if numbered:
            story.append(Paragraph(numbered.group(2), bullet_style, bulletText=f"{numbered.group(1)}."))
            idx += 1
            continue

        story.append(Paragraph(safe, body_style))
        idx += 1

    doc.build(story, onFirstPage=on_page, onLaterPages=on_page)


def to_latin1_safe(text: str) -> str:
    return text.encode("latin-1", errors="replace").decode("latin-1")


def build_pdf_fpdf(content: str, output: str, title: str | None) -> None:
    out = Path(output)
    out.parent.mkdir(parents=True, exist_ok=True)

    pdf = FPDF(format="A4")
    pdf.set_auto_page_break(auto=True, margin=15)
    pdf.add_page()

    if title:
        pdf.set_font("Helvetica", "B", 16)
        pdf.multi_cell(0, 10, to_latin1_safe(title))
        pdf.ln(2)

    pdf.set_font("Helvetica", size=11)
    for line in normalize_text(content).splitlines() or [""]:
        if not line:
            pdf.ln(4)
            continue
        safe_line = to_latin1_safe(line)
        if not safe_line.strip():
            pdf.ln(4)
            continue
        pdf.multi_cell(0, 6, safe_line)

    pdf.output(str(out))


def save_txt_fallback(content: str, output: str, title: str | None) -> Path:
    out = Path(output)
    out.parent.mkdir(parents=True, exist_ok=True)
    txt_out = out.with_suffix(".txt")
    txt_content = f"{title or 'Documento'}\n\n{content}\n"
    txt_out.write_text(txt_content, encoding="utf-8")
    return txt_out


def main() -> None:
    parser = argparse.ArgumentParser(description="Genera PDF simple desde texto o archivo")
    parser.add_argument("--input-file", help="Ruta a archivo de texto UTF-8")
    parser.add_argument("--input-text", help="Texto inline para convertir")
    parser.add_argument("--title", help="Título opcional")
    parser.add_argument("--theme", choices=["clean", "branded"], default="branded", help="Tema visual del PDF")
    parser.add_argument("--stats", choices=["on", "off"], default="on", help="Mostrar tarjetas de métricas")
    parser.add_argument("--output", required=True, help="Ruta de salida .pdf")
    args = parser.parse_args()

    content = read_input(args.input_file, args.input_text)

    if HAS_REPORTLAB:
        try:
            build_pdf_reportlab(content=content, output=args.output, title=args.title, theme=args.theme, stats=args.stats)
            print(f"PDF generado: {args.output}")
            return
        except Exception as error:
            print(f"Error con reportlab: {error}")

    if HAS_FPDF:
        try:
            build_pdf_fpdf(content=content, output=args.output, title=args.title)
            print(f"PDF generado: {args.output}")
            return
        except Exception as error:
            print(f"Error con fpdf2: {error}")

    txt_path = save_txt_fallback(content=content, output=args.output, title=args.title)
    print(f"No fue posible generar PDF. Texto guardado en: {txt_path}")


if __name__ == "__main__":
    main()
