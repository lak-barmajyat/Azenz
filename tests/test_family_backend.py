import unittest
from pathlib import Path
from unittest.mock import Mock

from database.models.d_familles import DFamilles, DFamillesTypeFamille
from modules.familles.liste_familles.model import ListeFamillesModel
from modules.familles.nouvelle_famille.model import NouvelleFamilleModel

ROOT = Path(__file__).resolve().parents[1]


class FamilyBackendTests(unittest.TestCase):
    def setUp(self) -> None:
        self.list_model = ListeFamillesModel()
        self.editor_model = NouvelleFamilleModel()
        self.addCleanup(self.list_model.shutdown)
        self.addCleanup(self.editor_model.shutdown)

    def test_serialize_matches_the_qml_contract(self) -> None:
        family = DFamilles(
            id=4,
            code_famille="RES",
            nom_famille="Réseaux",
            description="Équipements réseau",
            type_famille=DFamillesTypeFamille.PRODUIT,
            suivi_stock=1,
        )
        serialized = ListeFamillesModel._serialize(family, 20)
        self.assertEqual(
            serialized,
            {
                "id": 4,
                "code": "RES",
                "name": "Réseaux",
                "description": "Équipements réseau",
                "type": "Marchandise",
                "vat": 20.0,
                "stockTracked": True,
            },
        )

    def test_normalize_maps_every_supported_family_type(self) -> None:
        expected = {
            "Marchandise": DFamillesTypeFamille.PRODUIT,
            "Service": DFamillesTypeFamille.SERVICE,
            "Numérique": DFamillesTypeFamille.NUMERIQUE,
            "Matière première": DFamillesTypeFamille.MATIERE_PREMIERE,
        }
        for label, family_type in expected.items():
            with self.subTest(label=label):
                family = NouvelleFamilleModel._normalize(
                    {"code": "FAM-0001", "name": "Test", "type": label, "vat": 20}
                )
                self.assertIsInstance(family, dict)
                assert isinstance(family, dict)
                self.assertEqual(family["type"], family_type)

    def test_generated_code_uses_the_shared_family_series(self) -> None:
        session = Mock()
        session.scalars.return_value = ["FAM-0008"]
        code = NouvelleFamilleModel._query_next_code.__wrapped__(self.editor_model, session=session)
        self.assertEqual(code, "FAM-0009")

    def test_save_rechecks_code_and_stores_vat_and_creator(self) -> None:
        session = Mock()
        session.get.return_value = None
        session.scalar.side_effect = [5, None]
        session.scalars.return_value = ["FAM-0008"]

        def assign_id(record: DFamilles) -> None:
            record.id = 9

        session.add.side_effect = assign_id
        family = NouvelleFamilleModel._normalize(
            {
                "code": "FAM-0007",
                "automaticCode": True,
                "name": "Famille créée",
                "description": "Description",
                "type": "Service",
                "vat": 20,
                "stockTracked": False,
            }
        )
        assert isinstance(family, dict)
        result = NouvelleFamilleModel._save_record.__wrapped__(
            self.editor_model, family, 3, session=session
        )
        self.assertEqual(result, {"id": 9, "code": "FAM-0009"})
        saved = session.add.call_args.args[0]
        self.assertEqual(saved.cree_par, 3)
        self.assertEqual(saved.tva_id, 5)
        self.assertEqual(saved.type_famille, DFamillesTypeFamille.SERVICE)
        self.assertEqual(saved.suivi_stock, 0)

    def test_delete_is_blocked_when_articles_use_the_family(self) -> None:
        session = Mock()
        session.scalars.return_value = [4]
        session.scalar.return_value = 2
        result = ListeFamillesModel._delete_records.__wrapped__(
            self.list_model, [4], session=session
        )
        self.assertEqual(result, "family_in_use")
        session.execute.assert_not_called()

    def test_editor_exposes_all_database_family_types(self) -> None:
        source = (ROOT / "modules/familles/nouvelle_famille/NouvelleFamilleView.ui.qml").read_text(
            encoding="utf-8"
        )
        for label in ("Marchandise", "Service", "Numérique", "Matière première"):
            self.assertIn(f'qsTr("{label}")', source)


if __name__ == "__main__":
    unittest.main()
