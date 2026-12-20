from typing import Any

from PySide6.QtCore import QObject

from database.models.d_tiers import DTiersTypeTiers
from modules.partner_backend import PartnerEditorModel
from services.user_session import UserSession


class NouveauFournisseurModel(PartnerEditorModel):
    def __init__(
        self,
        parent: QObject | None = None,
        *,
        user_session: UserSession | None = None,
        unsaved_changes_manager: Any = None,
    ) -> None:
        super().__init__(
            DTiersTypeTiers.FOURNISSEUR,
            parent,
            user_session=user_session,
            unsaved_changes_manager=unsaved_changes_manager,
        )
