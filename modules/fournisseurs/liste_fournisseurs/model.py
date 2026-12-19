from PySide6.QtCore import QObject

from database.models.d_tiers import DTiersTypeTiers
from modules.partner_backend import PartnerListModel


class ListeFournisseursModel(PartnerListModel):
    def __init__(self, parent: QObject | None = None) -> None:
        super().__init__(DTiersTypeTiers.FOURNISSEUR, parent)
