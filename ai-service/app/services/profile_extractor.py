"""Turn the lines of a CV into profile fields (headline, phone, experience...)."""

import re
import unicodedata

from app.services.cv_parser import Line
from app.services.skill_extractor import extract_skills

# ---------------------------------------------------------------------------
# 1. Sections
# ---------------------------------------------------------------------------

# Section -> titles used in CVs (English + French), written without accents
SECTION_TITLES: dict[str, list[str]] = {
    "profile": ["professional profile", "profile", "summary", "about me",
                "profil", "profil professionnel", "objective", "objectif"],
    "experience": ["professional experience", "work experience", "experience",
                   "experiences", "experience professionnelle",
                   "experiences professionnelles", "internships", "stages",
                   "employment history"],
    "education": ["education", "formation", "formations", "academic background",
                  "parcours academique", "diplomes", "cursus"],
    "skills": ["technical skills", "skills", "competences",
               "competences techniques", "hard skills"],
    "projects": ["projects", "academic personal projects", "personal projects",
                 "academic projects", "projets", "projets academiques"],
    "languages": ["languages", "langues"],
    "other": ["certifications", "certificates", "interests", "hobbies",
              "centres d interet", "loisirs", "references", "activities"],
}


def _normalize(text: str) -> str:
    """'EXPÉRIENCES & Stages' -> 'experiences stages'."""
    text = unicodedata.normalize("NFKD", text)
    text = "".join(c for c in text if not unicodedata.combining(c))
    text = re.sub(r"[^a-z]+", " ", text.lower())
    return text.strip()


def _section_of(line: Line) -> str | None:
    """Return the section name if this line is a section title."""
    norm = _normalize(line.text)
    if not norm or len(norm) > 40:
        return None
    # A title is bold or written in CAPITALS
    if not (line.bold or line.text.isupper()):
        return None
    for section, titles in SECTION_TITLES.items():
        if norm in titles:
            return section
    for section, titles in SECTION_TITLES.items():
        if any(re.search(rf"\b{t}\b", norm) for t in titles):
            return section
    return None


def split_sections(lines: list[Line]) -> tuple[list[Line], dict[str, list[Line]]]:
    """Header (lines before the first title) + lines of each section."""
    header: list[Line] = []
    sections: dict[str, list[Line]] = {}
    current: str | None = None

    for line in lines:
        section = _section_of(line)
        if section:
            current = section
            sections.setdefault(section, [])
        elif current is None:
            header.append(line)
        else:
            sections[current].append(line)

    return header, sections


# ---------------------------------------------------------------------------
# 2. Dates / periods
# ---------------------------------------------------------------------------

_MONTHS = (
    "jan|janv|january|janvier|feb|fev|february|fevrier|mar|mars|march|apr|avr|"
    "april|avril|may|mai|jun|juin|june|jul|juil|july|juillet|aug|aout|august|"
    "sep|sept|september|septembre|oct|october|octobre|nov|november|novembre|"
    "dec|december|decembre"
)
_YEAR = re.compile(r"\b(19|20)\d{2}\b")
_DATE_START = re.compile(
    rf"\b(({_MONTHS})\b\.?|(19|20)\d{{2}}\b|since|depuis|present|aujourd)",
    re.IGNORECASE,
)


def _has_year(text: str) -> bool:
    return bool(_YEAR.search(text))


def _normalize_keep_case(text: str) -> str:
    """Remove accents but keep the same length (positions stay valid)."""
    return "".join(
        unicodedata.normalize("NFKD", c)[0] if c.strip() else c for c in text
    )


def _clean_title(text: str) -> str:
    return text.strip(" |–—-,:").strip()


def split_period(text: str) -> tuple[str, str]:
    """'Internship – ERP May – July 2025' -> ('Internship – ERP', 'May – July 2025')."""
    plain = _normalize_keep_case(text)
    for match in _DATE_START.finditer(plain):
        start = match.start()
        rest = text[start:].strip()
        if start > 0 and _has_year(rest) and len(rest) <= 40:
            return _clean_title(text[:start]), rest
    return _clean_title(text), ""


def _parse_meta(text: str) -> tuple[str, str]:
    """'Salvia, Safi | June 2023' -> (place='Salvia, Safi', period='June 2023')."""
    place, period = [], []
    for part in re.split(r"\s*\|\s*", text):
        (period if _has_year(part) else place).append(part.strip())
    return ", ".join(p for p in place if p), " ".join(period)


def _is_meta(line: Line) -> bool:
    """Short non-bold line with a year: dates / place of an entry."""
    return not line.bold and _has_year(line.text) and len(line.text) <= 60


_BULLET = re.compile(r"^[•▪◦●\-–*·]\s*")


def _strip_bullet(text: str) -> str:
    return _BULLET.sub("", text).strip()


# ---------------------------------------------------------------------------
# 3. Experience & education
# ---------------------------------------------------------------------------

def parse_experience(lines: list[Line]) -> list[dict]:
    entries: list[dict] = []
    pending_meta: tuple[str, str] | None = None  # meta seen before its title

    for i, line in enumerate(lines):
        next_is_title = i + 1 < len(lines) and lines[i + 1].bold
        text = _strip_bullet(line.text)
        if not text:
            continue

        if line.bold:
            title, period = split_period(text)
            entry = {"title": title, "company": "", "period": period,
                     "description": []}
            if pending_meta:
                place, meta_period = pending_meta
                entry["company"] = entry["company"] or place
                entry["period"] = entry["period"] or meta_period
                pending_meta = None
            entries.append(entry)
            continue

        if not entries:
            continue  # text before the first job title: ignore

        current = entries[-1]

        if _is_meta(line):
            place, period = _parse_meta(text)
            if current["period"] and next_is_title:
                pending_meta = (place, period)  # belongs to the next entry
            else:
                current["period"] = current["period"] or period
                current["company"] = current["company"] or place
            continue

        # First short line without a final "." right after the title = company
        if (not current["company"] and not current["description"]
                and len(text) <= 70 and not text.endswith(".")):
            current["company"] = text
            continue

        current["description"].append(text)

    return [
        {
            "title": e["title"][:120],
            "company": e["company"][:120],
            "period": e["period"][:60],
            "description": "\n".join(e["description"])[:1000],
        }
        for e in entries
        if e["title"]
    ]


# Words that start the name of a school
_SCHOOL_WORDS = re.compile(
    r"\b(universit[eé]|university|lyc[eé]e|[eé]cole|institut[e]?|facult[eé]|"
    r"faculty|ista|ofppt|ensa|ensias|emsi|est|encg|college|high school of)\b",
    re.IGNORECASE,
)


def parse_education(lines: list[Line]) -> list[dict]:
    entries: list[dict] = []

    for line in lines:
        text = _strip_bullet(line.text)
        if not text:
            continue

        if line.bold:
            # "Degree – Field School, City | 2021"
            main, _, period = text.partition("|")
            degree, school = main.strip(), ""
            match = _SCHOOL_WORDS.search(main)
            if match and match.start() > 0:
                degree, school = main[: match.start()], main[match.start():]
            entries.append({
                "degree": _clean_title(degree),
                "school": school.strip(),
                "period": period.strip(),
            })
            continue

        if not entries:
            continue

        # "School name | 2024 – 2025" under the degree
        current = entries[-1]
        main, _, period = text.partition("|")
        if not current["school"]:
            if not period and _has_year(main) and len(main) <= 40:
                current["period"] = current["period"] or main.strip()
            else:
                current["school"] = main.strip()
                current["period"] = current["period"] or period.strip()

    result = []
    for e in entries:
        school = e["school"] or e["degree"]  # school is required
        degree = e["degree"] if e["school"] else ""
        if school:
            result.append({
                "school": school[:120],
                "degree": degree[:120],
                "period": e["period"][:60],
            })
    return result


# ---------------------------------------------------------------------------
# 4. Header: name, headline, phone, location
# ---------------------------------------------------------------------------

_PHONE = re.compile(r"(\+?\d[\d\s().-]{7,}\d)")


def _is_contact(text: str) -> bool:
    return bool("@" in text or "http" in text.lower() or "|" in text
                or _PHONE.search(text) or "linkedin" in text.lower())


def parse_header(header: list[Line]) -> dict:
    result = {"name": "", "headline": "", "phone": "", "location": ""}
    if not header:
        return result

    # Name = biggest text at the top
    name_line = max(header[:3], key=lambda l: l.size)
    result["name"] = name_line.text

    for line in header:
        if line is name_line:
            continue
        if not _is_contact(line.text) and len(line.text) <= 80:
            result["headline"] = line.text
            break

    contact = " | ".join(l.text for l in header if _is_contact(l.text))

    phone = _PHONE.search(contact)
    if phone:
        result["phone"] = re.sub(r"\s+", " ", phone.group(1)).strip()

    # Location = the contact part that is not phone / email / link / label
    for part in re.split(r"\s*[|•]\s*", contact):
        p = part.strip()
        if (p and "@" not in p and ":" not in p and "http" not in p.lower()
                and not _PHONE.search(p) and not any(ch.isdigit() for ch in p)
                and len(p) <= 40):
            result["location"] = ", ".join(w.strip().title() for w in p.split(","))
            break

    return result


# ---------------------------------------------------------------------------
# 5. Everything together
# ---------------------------------------------------------------------------

def extract_profile(lines: list[Line]) -> dict:
    header, sections = split_sections(lines)
    full_text = "\n".join(l.text for l in lines)

    head = parse_header(header)
    about = " ".join(l.text for l in sections.get("profile", []))

    return {
        "name": head["name"],
        "headline": head["headline"][:120],
        "phone": head["phone"][:30],
        "location": head["location"][:120],
        "about": re.sub(r"\s+", " ", about).strip()[:2000],
        "skills": extract_skills(full_text)[:50],
        "experience": parse_experience(sections.get("experience", []))[:20],
        "education": parse_education(sections.get("education", []))[:10],
    }
