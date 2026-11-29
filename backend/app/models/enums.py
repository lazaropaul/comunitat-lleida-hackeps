"""Allowed values for the text columns that have CHECK constraints.

Pydantic schemas use these too. If you add a value here, also add a migration
that updates the matching CHECK constraint.
"""

from enum import StrEnum


class ReportCategory(StrEnum):
    SIDEWALK = "sidewalk"
    BINS = "bins"
    FURNITURE = "furniture"
    LIGHTING = "lighting"
    GRAFFITI = "graffiti"
    TREES = "trees"
    NOISE = "noise"
    POTHOLES = "potholes"
    OTHER = "other"


class ReportStatus(StrEnum):
    OPEN = "open"
    IN_PROGRESS = "in_progress"
    RESOLVED = "resolved"


class IncidentType(StrEnum):
    """The Flutter app's incident types. Values are the app's enum names, unchanged."""

    CONTENIDOR_PLE = "contenidorPle"
    CONTENIDOR_TRENCAT = "contenidorTrencat"
    RESIDUS_FORA = "residusFora"
    PARADA_MALMESA = "paradaMalmesa"
    PARADA_SENSE_INFO = "paradaSenseInfo"
    CALCADA = "calcada"
    ENLLUMENAT = "enllumenat"
    ABOCAMENT = "abocament"
    ALTRES = "altres"


# Each app type counts under one statistics category.
CATEGORY_OF_TYPE: dict[IncidentType, ReportCategory] = {
    IncidentType.CONTENIDOR_PLE: ReportCategory.BINS,
    IncidentType.CONTENIDOR_TRENCAT: ReportCategory.BINS,
    IncidentType.RESIDUS_FORA: ReportCategory.BINS,
    IncidentType.PARADA_MALMESA: ReportCategory.FURNITURE,
    IncidentType.PARADA_SENSE_INFO: ReportCategory.OTHER,
    IncidentType.CALCADA: ReportCategory.POTHOLES,
    IncidentType.ENLLUMENAT: ReportCategory.LIGHTING,
    IncidentType.ABOCAMENT: ReportCategory.OTHER,
    IncidentType.ALTRES: ReportCategory.OTHER,
}

# For reports created with only a category (older clients, demo data).
DEFAULT_TYPE_OF_CATEGORY: dict[ReportCategory, IncidentType] = {
    ReportCategory.BINS: IncidentType.CONTENIDOR_PLE,
    ReportCategory.LIGHTING: IncidentType.ENLLUMENAT,
    ReportCategory.POTHOLES: IncidentType.CALCADA,
    ReportCategory.SIDEWALK: IncidentType.CALCADA,
}

# The app's labels, used as the title when none is given.
TYPE_LABEL: dict[IncidentType, str] = {
    IncidentType.CONTENIDOR_PLE: "Contenidor ple",
    IncidentType.CONTENIDOR_TRENCAT: "Contenidor trencat",
    IncidentType.RESIDUS_FORA: "Residus fora del contenidor",
    IncidentType.PARADA_MALMESA: "Marquesina o banc malmès",
    IncidentType.PARADA_SENSE_INFO: "Falta informació d'horaris",
    IncidentType.CALCADA: "Forat a la calçada o vorera",
    IncidentType.ENLLUMENAT: "Enllumenat espatllat",
    IncidentType.ABOCAMENT: "Abocament il·legal",
    IncidentType.ALTRES: "Altres",
}


def default_type_for(category: ReportCategory) -> IncidentType:
    return DEFAULT_TYPE_OF_CATEGORY.get(category, IncidentType.ALTRES)


class Vote(StrEnum):
    """A user's opinion on someone else's report: "I've seen it too" or "I don't support it"."""

    SUPPORT = "support"
    NO_SUPPORT = "no_support"


class ShareKind(StrEnum):
    """What a share post shows. The app draws the card from `payload`."""

    STATS = "stats"  # the app's ActivityStats
    WRAP = "wrap"  # the monthly wrap
    ACHIEVEMENT = "achievement"


class EventType(StrEnum):
    REPORT_CREATED = "report_created"
    LIKED = "liked"  # a support vote
    REJECTED = "rejected"  # a no-support vote
    COMMENTED = "commented"
    STATUS_CHANGED = "status_changed"
    FOLLOWED = "followed"


class CivicActionType(StrEnum):
    """Actions that earn points: the app's CivicActionType names in snake_case."""

    REPORT = "report"
    CONFIRM_REPORT = "confirm_report"
    REPORT_RESOLVED = "report_resolved"
    RECYCLE = "recycle"
    PUBLIC_TRANSPORT = "public_transport"
    WALK = "walk"
    LOCAL_SHOP = "local_shop"
    SHARE_STATS = "share_stats"


class PlaceKind(StrEnum):
    """Places with a QR code. The value is the `<kind>` in `lleida:<kind>:<id>:<sig>`."""

    BUS = "bus"
    COMERC = "comerc"


class RewardKind(StrEnum):
    FOOD = "food"
    CULTURE = "culture"
    SPORT = "sport"
    SHOP = "shop"
    TRANSPORT = "transport"


class CitizenProfile(StrEnum):
    """The kinds of citizen a report's perspectives talk about (the app's CitizenProfile)."""

    NEIGHBOUR = "neighbour"
    YOUTH = "youth"
    SHOPKEEPER = "shopkeeper"
    NIGHT_WOMAN = "night_woman"
    ELDERLY = "elderly"


class AISource(StrEnum):
    """Who wrote a generated text: Claude, or the rules used without it."""

    AI = "ai"
    RULES = "rules"


class PoiLayer(StrEnum):
    """The app's map layers (PoiLayer in lleida_map/lib/models/poi.dart), names unchanged."""

    BUS_STOP = "busStop"
    BOTIGA_ALIMENTACIO = "botigaAlimentacio"
    BOTIGA_ROBA = "botigaRoba"
    BOTIGA_ELECTRO = "botigaElectro"
    BOTIGA_BELLESA = "botigaBellesa"
    BOTIGA_ALTRES = "botigaAltres"
    ENVASOS = "envasos"
    PAPER = "paper"
    VIDRE = "vidre"
    ORGANICA = "organica"
    REBUIG = "rebuig"
    ILLA = "illa"
    DEIXALLERIA = "deixalleria"
    DEIXALLERIA_MOBIL = "deixalleriaMobil"
    ALTRES = "altres"


def sql_in_list(enum: type[StrEnum]) -> str:
    """Render the enum's values for a CHECK, e.g. `'open', 'resolved'`."""
    return ", ".join(f"'{member.value}'" for member in enum)
