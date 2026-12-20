import unittest
from unittest.mock import Mock

from database.models.d_tiers import DTiers, DTiersTypeTiers
from modules.clients.liste_clients import ListeClientsModel
from modules.clients.nouveau_client import NouveauClientModel
from modules.fournisseurs.liste_fournisseurs import ListeFournisseursModel
from modules.fournisseurs.nouveau_fournisseur import NouveauFournisseurModel
from modules.partner_backend import PartnerEditorModel, PartnerListModel


class PartnerBackendTests(unittest.TestCase):
    def test_window_models_are_scoped_to_their_partner_type(self) -> None:
        models = [
            ListeClientsModel(),
            NouveauClientModel(),
            ListeFournisseursModel(),
            NouveauFournisseurModel(),
        ]
        self.addCleanup(lambda: [model.shutdown() for model in models])
        self.assertEqual(models[0]._tier_type, DTiersTypeTiers.CLIENT)
        self.assertEqual(models[1]._tier_type, DTiersTypeTiers.CLIENT)
        self.assertEqual(models[2]._tier_type, DTiersTypeTiers.FOURNISSEUR)
        self.assertEqual(models[3]._tier_type, DTiersTypeTiers.FOURNISSEUR)

    def test_normalize_trims_values_and_rejects_invalid_records(self) -> None:
        self.assertEqual(PartnerEditorModel._normalize({}), "required_fields")
        self.assertEqual(
            PartnerEditorModel._normalize({"id": "invalid", "code": "CL001", "name": "Client"}),
            "invalid_id",
        )
        partner = PartnerEditorModel._normalize(
            {
                "id": 7,
                "code": " CL007 ",
                "name": " Atlas Distribution ",
                "email": " contact@example.test ",
                "comment": "   ",
            }
        )
        self.assertIsInstance(partner, dict)
        assert isinstance(partner, dict)
        self.assertEqual(partner["code"], "CL007")
        self.assertEqual(partner["name"], "Atlas Distribution")
        self.assertEqual(partner["email"], "contact@example.test")
        self.assertIsNone(partner["comment"])

    def test_serialize_matches_the_existing_qml_contract(self) -> None:
        record = DTiers(
            id=3,
            code_tiers="FR003",
            raison_sociale="Fournisseur test",
            type_tiers=DTiersTypeTiers.FOURNISSEUR,
            nom_commercial="Nom commercial",
            telephone="0522000000",
            commentaire="Commentaire",
        )
        serialized = PartnerListModel._serialize(record)
        self.assertEqual(serialized["id"], 3)
        self.assertEqual(serialized["code"], "FR003")
        self.assertEqual(serialized["name"], "Fournisseur test")
        self.assertEqual(serialized["commercialName"], "Nom commercial")
        self.assertEqual(serialized["phone"], "0522000000")
        self.assertEqual(serialized["description"], "Commentaire")

    def test_save_creates_a_typed_record_with_creator_attribution(self) -> None:
        model = NouveauClientModel()
        self.addCleanup(model.shutdown)
        session = Mock()
        session.get.return_value = None
        session.scalar.return_value = None

        def assign_id(record: DTiers) -> None:
            record.id = 42

        session.add.side_effect = assign_id
        partner = PartnerEditorModel._normalize(
            {
                "code": "CL042",
                "name": "Client créé",
                "commercialName": "Client",
                "phone": "0522000000",
                "city": "Casablanca",
            }
        )
        assert isinstance(partner, dict)
        result = PartnerEditorModel._save_record.__wrapped__(model, partner, 9, session=session)
        self.assertEqual(result, {"id": 42, "code": "CL042"})
        saved = session.add.call_args.args[0]
        self.assertEqual(saved.type_tiers, DTiersTypeTiers.CLIENT)
        self.assertEqual(saved.cree_par, 9)
        self.assertEqual(saved.code_tiers, "CL042")
        self.assertEqual(saved.ville, "Casablanca")

    def test_generated_codes_use_the_client_and_supplier_series(self) -> None:
        client_model = NouveauClientModel()
        supplier_model = NouveauFournisseurModel()
        self.addCleanup(client_model.shutdown)
        self.addCleanup(supplier_model.shutdown)
        client_session = Mock()
        client_session.scalars.return_value = ["CLI-0040"]
        supplier_session = Mock()
        supplier_session.scalars.return_value = ["FRN-0020"]
        client_code = PartnerEditorModel._query_next_code.__wrapped__(
            client_model, session=client_session
        )
        supplier_code = PartnerEditorModel._query_next_code.__wrapped__(
            supplier_model, session=supplier_session
        )
        self.assertEqual(client_code, "CLI-0041")
        self.assertEqual(supplier_code, "FRN-0021")

    def test_save_rechecks_an_automatic_code_inside_the_transaction(self) -> None:
        model = NouveauClientModel()
        self.addCleanup(model.shutdown)
        session = Mock()
        session.get.return_value = None
        session.scalars.return_value = ["CLI-0040"]
        session.scalar.return_value = None

        def assign_id(record: DTiers) -> None:
            record.id = 41

        session.add.side_effect = assign_id
        partner = PartnerEditorModel._normalize(
            {
                "code": "CLI-0039",
                "automaticCode": True,
                "name": "Nouveau client",
            }
        )
        assert isinstance(partner, dict)
        result = PartnerEditorModel._save_record.__wrapped__(model, partner, 3, session=session)
        self.assertEqual(result, {"id": 41, "code": "CLI-0041"})
        self.assertEqual(session.add.call_args.args[0].code_tiers, "CLI-0041")

    def test_save_cannot_edit_a_partner_from_the_other_directory(self) -> None:
        model = NouveauClientModel()
        self.addCleanup(model.shutdown)
        session = Mock()
        session.get.return_value = DTiers(
            id=8,
            code_tiers="FR008",
            raison_sociale="Fournisseur",
            type_tiers=DTiersTypeTiers.FOURNISSEUR,
        )
        partner = PartnerEditorModel._normalize({"id": 8, "code": "FR008", "name": "Fournisseur"})
        assert isinstance(partner, dict)
        result = PartnerEditorModel._save_record.__wrapped__(model, partner, None, session=session)
        self.assertEqual(result, "not_found")
        session.flush.assert_not_called()

    def test_delete_is_blocked_when_a_partner_is_in_use(self) -> None:
        model = ListeClientsModel()
        self.addCleanup(model.shutdown)
        session = Mock()
        session.scalars.return_value = [5]
        session.scalar.side_effect = [1, 0]
        result = PartnerListModel._delete_records.__wrapped__(model, [5], session=session)
        self.assertEqual(result, "tier_in_use")
        session.execute.assert_not_called()


if __name__ == "__main__":
    unittest.main()
