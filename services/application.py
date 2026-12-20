"""Qt objects stay alive here until the application event loop finishes."""

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

from modules.achats.liste_achats.model import ListeAchatsModel
from modules.achats.nouveau_doc import NouveauDocModel as NouveauDocAchatsModel
from modules.articles.liste_articles import ListeArticlesModel
from modules.articles.nouvel_article import NouvelArticleModel
from modules.clients.liste_clients import ListeClientsModel
from modules.clients.nouveau_client import NouveauClientModel
from modules.familles.liste_familles import ListeFamillesModel
from modules.familles.nouvelle_famille import NouvelleFamilleModel
from modules.fournisseurs.liste_fournisseurs import ListeFournisseursModel
from modules.fournisseurs.nouveau_fournisseur import NouveauFournisseurModel
from modules.login.model import LoginModel
from modules.reglements.liste_reglements import ListeReglementsModel
from modules.reglements.nouveau_reglement import NouveauReglementModel
from modules.stockage.liste_stock import ListeStockModel
from modules.stockage.nouveau_document import NouveauDocumentModel
from modules.ventes.liste_ventes.model import ListeVentesModel
from modules.ventes.nouveau_doc import NouveauDocModel
from services.connection_monitor import DatabaseConnectionMonitor
from services.logger import get_logger
from services.paths import PROJECT_ROOT, QML_DIR
from services.unsaved_changes_manager import UnsavedChangesManager
from services.user_session import UserSession


def run_application(argv: list[str]) -> int:
    app = QGuiApplication(argv)
    app.setApplicationName("Azenz")
    app.setOrganizationName("LakSoftware")
    engine = QQmlApplicationEngine()
    connection_monitor = DatabaseConnectionMonitor(engine)
    user_session = UserSession()
    unsaved_changes_manager = UnsavedChangesManager(engine)
    document_model = NouveauDocModel(
        engine, user_session=user_session, unsaved_changes_manager=unsaved_changes_manager
    )
    purchase_document_model = NouveauDocAchatsModel(
        engine, user_session=user_session, unsaved_changes_manager=unsaved_changes_manager
    )
    stock_document_model = NouveauDocumentModel(
        engine, user_session=user_session, unsaved_changes_manager=unsaved_changes_manager
    )
    article_editor_model = NouvelArticleModel(
        engine, user_session=user_session, unsaved_changes_manager=unsaved_changes_manager
    )
    client_editor_model = NouveauClientModel(
        engine, user_session=user_session, unsaved_changes_manager=unsaved_changes_manager
    )
    supplier_editor_model = NouveauFournisseurModel(
        engine, user_session=user_session, unsaved_changes_manager=unsaved_changes_manager
    )
    family_editor_model = NouvelleFamilleModel(
        engine, user_session=user_session, unsaved_changes_manager=unsaved_changes_manager
    )
    app.aboutToQuit.connect(document_model.shutdown)
    app.aboutToQuit.connect(purchase_document_model.shutdown)
    app.aboutToQuit.connect(stock_document_model.shutdown)
    app.aboutToQuit.connect(article_editor_model.shutdown)
    app.aboutToQuit.connect(client_editor_model.shutdown)
    app.aboutToQuit.connect(supplier_editor_model.shutdown)
    app.aboutToQuit.connect(family_editor_model.shutdown)
    app.aboutToQuit.connect(connection_monitor.shutdown)
    engine.rootContext().setContextProperty("nouveauDocModel", document_model)
    engine.rootContext().setContextProperty("nouveauDocAchatsModel", purchase_document_model)
    engine.rootContext().setContextProperty("nouveauDocumentModel", stock_document_model)
    engine.rootContext().setContextProperty("nouvelArticleModel", article_editor_model)
    engine.rootContext().setContextProperty("nouveauClientModel", client_editor_model)
    engine.rootContext().setContextProperty("nouveauFournisseurModel", supplier_editor_model)
    engine.rootContext().setContextProperty("nouvelleFamilleModel", family_editor_model)
    engine.rootContext().setContextProperty("unsavedChangesManager", unsaved_changes_manager)
    model = LoginModel(engine, user_session=user_session)
    sales_model = ListeVentesModel(engine)
    purchase_model = ListeAchatsModel(engine)
    stock_model = ListeStockModel(engine)
    article_model = ListeArticlesModel(engine)
    client_model = ListeClientsModel(engine)
    supplier_model = ListeFournisseursModel(engine)
    family_model = ListeFamillesModel(engine)
    payments_model = ListeReglementsModel(engine)
    payment_editor_model = NouveauReglementModel(
        engine, user_session=user_session, unsaved_changes_manager=unsaved_changes_manager
    )
    engine.addImportPath(str(PROJECT_ROOT))
    engine.addImportPath(str(QML_DIR))
    engine.rootContext().setContextProperty("loginModel", model)
    engine.rootContext().setContextProperty("listeVentesModel", sales_model)
    engine.rootContext().setContextProperty("listeAchatsModel", purchase_model)
    engine.rootContext().setContextProperty("listeStockModel", stock_model)
    engine.rootContext().setContextProperty("listeArticlesModel", article_model)
    engine.rootContext().setContextProperty("listeClientsModel", client_model)
    engine.rootContext().setContextProperty("listeFournisseursModel", supplier_model)
    engine.rootContext().setContextProperty("listeFamillesModel", family_model)
    engine.rootContext().setContextProperty("listeReglementsModel", payments_model)
    engine.rootContext().setContextProperty("nouveauReglementModel", payment_editor_model)
    engine.rootContext().setContextProperty("databaseConnectionMonitor", connection_monitor)
    app.aboutToQuit.connect(model.shutdown)
    app.aboutToQuit.connect(sales_model.shutdown)
    app.aboutToQuit.connect(purchase_model.shutdown)
    app.aboutToQuit.connect(stock_model.shutdown)
    app.aboutToQuit.connect(article_model.shutdown)
    app.aboutToQuit.connect(client_model.shutdown)
    app.aboutToQuit.connect(supplier_model.shutdown)
    app.aboutToQuit.connect(family_model.shutdown)
    app.aboutToQuit.connect(payments_model.shutdown)
    app.aboutToQuit.connect(payment_editor_model.shutdown)
    engine.load(QUrl.fromLocalFile(str(QML_DIR / "App.qml")))
    if not engine.rootObjects():
        raise RuntimeError("Unable to load the application UI")
    connection_monitor.start()
    get_logger(__name__).info("Azenz started successfully")
    return app.exec()
