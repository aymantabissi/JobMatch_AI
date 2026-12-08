"""Read a PDF CV and return its text as clean lines, in reading order."""

import io
from dataclasses import dataclass

import pdfplumber


@dataclass
class Line:
    """One visual line of the CV."""

    text: str
    bold: bool    # most words are bold -> often a title (job, degree, school)
    size: float   # font size -> big text = name or section heading
    page: int


def extract_lines(pdf_bytes: bytes, max_pages: int = 5) -> list[Line]:
    """Return every line of the PDF, from top to bottom."""
    lines: list[Line] = []

    with pdfplumber.open(io.BytesIO(pdf_bytes)) as pdf:
        for page_no, page in enumerate(pdf.pages[:max_pages]):
            # Each word comes with its position (top, x0), font and size
            words = page.extract_words(extra_attrs=["fontname", "size"])

            # Group the words that are at (almost) the same height = one line
            rows: list[list[dict]] = []
            for word in sorted(words, key=lambda w: (round(w["top"]), w["x0"])):
                if rows and abs(rows[-1][0]["top"] - word["top"]) <= 3:
                    rows[-1].append(word)
                else:
                    rows.append([word])

            for row in rows:
                row.sort(key=lambda w: w["x0"])  # left -> right
                text = " ".join(w["text"] for w in row).strip()
                if not text:
                    continue

                bold_words = sum("bold" in w["fontname"].lower() for w in row)
                lines.append(
                    Line(
                        text=text,
                        bold=bold_words >= len(row) / 2,
                        size=max(w["size"] for w in row),
                        page=page_no,
                    )
                )

    return lines


def extract_text(pdf_bytes: bytes) -> str:
    """Full text of the CV (one line per visual line)."""
    return "\n".join(line.text for line in extract_lines(pdf_bytes))
