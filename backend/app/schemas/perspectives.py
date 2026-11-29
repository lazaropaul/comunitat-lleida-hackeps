from pydantic import BaseModel, Field

from app.models.enums import AISource, CitizenProfile


class PerspectiveImpact(BaseModel):
    """The keys of the app's PerspectiveImpact.fromJson."""

    profile: CitizenProfile
    score: int = Field(ge=-2, le=2, description="From -2 (very negative) to +2 (very positive)")
    comment: str = Field(description="One short sentence, in Catalan")


class PerspectivesOut(BaseModel):
    items: list[PerspectiveImpact] = Field(description="The 5 profiles, each once")
    source: AISource = Field(description="`ai`: written by Claude. `rules`: the fixed texts")
