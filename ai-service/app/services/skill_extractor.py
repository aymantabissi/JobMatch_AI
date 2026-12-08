"""Find known technical skills in a text (CV or job description)."""

import re

# Canonical name -> other ways people write it.
# The canonical name is what we save in the profile.
SKILLS: dict[str, list[str]] = {
    # Languages
    "JavaScript": ["javascript", "js", "es6"],
    "TypeScript": ["typescript", "ts"],
    "Python": ["python"],
    "Java": ["java"],
    "C#": ["c#", "csharp"],
    "C++": ["c++", "cpp"],
    "PHP": ["php"],
    "Dart": ["dart"],
    "Kotlin": ["kotlin"],
    "Swift": ["swift"],
    "SQL": ["sql"],
    "HTML": ["html", "html5"],
    "CSS": ["css", "css3"],
    # Frontend
    "React": ["react", "react.js", "reactjs"],
    "Next.js": ["next.js", "nextjs"],
    "Angular": ["angular"],
    "Vue.js": ["vue", "vue.js", "vuejs"],
    "Tailwind CSS": ["tailwind", "tailwind css", "tailwindcss"],
    "Bootstrap": ["bootstrap"],
    "Redux": ["redux"],
    # Mobile
    "Flutter": ["flutter"],
    "React Native": ["react native"],
    "Android": ["android"],
    # Backend
    "Node.js": ["node", "node.js", "nodejs"],
    "Express.js": ["express", "express.js", "expressjs"],
    "Spring Boot": ["spring boot", "springboot"],
    "Django": ["django"],
    "Flask": ["flask"],
    "FastAPI": ["fastapi"],
    "Laravel": ["laravel"],
    "Symfony": ["symfony"],
    ".NET": [".net", "asp.net", "dotnet"],
    "REST API": ["rest api", "api rest", "restful", "rest apis"],
    "GraphQL": ["graphql"],
    "Socket.io": ["socket.io", "socketio"],
    "WebSocket": ["websocket", "websockets"],
    # Databases
    "MongoDB": ["mongodb", "mongo"],
    "MySQL": ["mysql"],
    "PostgreSQL": ["postgresql", "postgres"],
    "SQLite": ["sqlite"],
    "Firebase": ["firebase"],
    "Redis": ["redis"],
    "Oracle": ["oracle"],
    # AI / Data
    "Machine Learning": ["machine learning", "ml"],
    "Deep Learning": ["deep learning"],
    "NLP": ["nlp", "natural language processing"],
    "LLM": ["llm", "llms", "large language models", "large language model"],
    "RAG": ["rag", "retrieval-augmented generation"],
    "Computer Vision": ["computer vision", "opencv"],
    "Scikit-learn": ["scikit-learn", "sklearn", "scikit learn"],
    "TensorFlow": ["tensorflow"],
    "PyTorch": ["pytorch"],
    "Keras": ["keras"],
    "XGBoost": ["xgboost"],
    "Pandas": ["pandas"],
    "NumPy": ["numpy"],
    "Matplotlib": ["matplotlib"],
    "Data Analysis": ["data analysis", "eda", "exploratory data analysis"],
    "Power BI": ["power bi", "powerbi"],
    # DevOps / Tools
    "Docker": ["docker"],
    "Docker Compose": ["docker compose", "docker-compose"],
    "Kubernetes": ["kubernetes", "k8s"],
    "Git": ["git"],
    "GitHub": ["github"],
    "GitLab": ["gitlab"],
    "CI/CD": ["ci/cd", "cicd"],
    "Linux": ["linux"],
    "AWS": ["aws", "amazon web services"],
    "Azure": ["azure"],
    "Vercel": ["vercel"],
    "Postman": ["postman"],
    "Cloudinary": ["cloudinary"],
    "Figma": ["figma"],
    "UML": ["uml"],
    "Agile / Scrum": ["agile", "scrum"],
    "Jira": ["jira"],
}

# A skill must not be glued to letters/digits or ".+#" (so "Java" does not
# match "JavaScript", "SQL" does not match "MySQL", "Git" not "GitHub").
_EDGE = r"[\w.+#]"


def _pattern(alias: str) -> re.Pattern:
    # Allow "spring boot" to match "Spring  Boot" or "Spring-Boot"
    body = r"[\s\-]+".join(re.escape(part) for part in alias.split())
    # After the skill: no letter/digit/+/#, and a "." only if it ends the
    # sentence ("…MongoDB." matches, "Node" does not match inside "Node.js")
    return re.compile(rf"(?<!{_EDGE}){body}(?![\w+#]|\.\w)", re.IGNORECASE)


# Compile every alias once, when the module is loaded
_COMPILED: list[tuple[str, re.Pattern]] = [
    (skill, _pattern(alias)) for skill, aliases in SKILLS.items() for alias in aliases
]


def extract_skills(text: str) -> list[str]:
    """Skills found in the text, in the order they first appear."""
    # 1. Every match of every alias: (start, end, skill)
    matches = [
        (m.start(), m.end(), skill)
        for skill, pattern in _COMPILED
        for m in pattern.finditer(text)
    ]

    # 2. Longest matches win: "Tailwind CSS" hides the "CSS" inside it,
    #    "React Native" hides "React"
    matches.sort(key=lambda m: m[0] - m[1])
    taken: list[tuple[int, int]] = []
    first_seen: dict[str, int] = {}

    for start, end, skill in matches:
        if any(start < e and end > s for s, e in taken):
            continue  # overlaps a longer skill already kept
        taken.append((start, end))
        first_seen[skill] = min(start, first_seen.get(skill, start))

    # 3. Order = position of the first occurrence in the text
    return sorted(first_seen, key=first_seen.get)
