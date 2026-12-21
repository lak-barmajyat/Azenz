"""Qt objects stay alive here until the application event loop finishes."""

from collections.abc import Callable

from PySide6.QtCore import QObject, QUrl, Slot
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


class SessionLifecycle(QObject):
    """Own all models and cached backend state for one authenticated session."""

    def __init__(
        self,
        engine: QQmlApplicationEngine,
        user_session: UserSession,
        unsaved_changes_manager: UnsavedChangesManager,
    ) -> None:
        super().__init__(engine)
        self._engine = engine
        self._user_session = user_session
        self._unsaved_changes_manager = unsaved_changes_manager
        self._models: dict[str, QObject] = {}
        for name in self._model_factories():
            self._engine.rootContext().setContextProperty(name, None)

    def _model_factories(self) -> dict[str, Callable[[], QObject]]:
        parent = self._engine
        manager = self._unsaved_changes_manager
        session = self._user_session
        return {
            "nouveauDocModel": lambda: NouveauDocModel(
                parent, user_session=session, unsaved_changes_manager=manager
            ),
            "nouveauDocAchatsModel": lambda: NouveauDocAchatsModel(
                parent, user_session=session, unsaved_changes_manager=manager
            ),
            "nouveauDocumentModel": lambda: NouveauDocumentModel(
                parent, user_session=session, unsaved_changes_manager=manager
            ),
            "nouvelArticleModel": lambda: NouvelArticleModel(
                parent, user_session=session, unsaved_changes_manager=manager
            ),
            "nouveauClientModel": lambda: NouveauClientModel(
                parent, user_session=session, unsaved_changes_manager=manager
            ),
            "nouveauFournisseurModel": lambda: NouveauFournisseurModel(
                parent, user_session=session, unsaved_changes_manager=manager
            ),
            "nouvelleFamilleModel": lambda: NouvelleFamilleModel(
                parent, user_session=session, unsaved_changes_manager=manager
            ),
            "nouveauReglementModel": lambda: NouveauReglementModel(
                parent, user_session=session, unsaved_changes_manager=manager
            ),
            "listeVentesModel": lambda: ListeVentesModel(parent),
            "listeAchatsModel": lambda: ListeAchatsModel(parent),
            "listeStockModel": lambda: ListeStockModel(parent),
            "listeArticlesModel": lambda: ListeArticlesModel(parent),
            "listeClientsModel": lambda: ListeClientsModel(parent),
            "listeFournisseursModel": lambda: ListeFournisseursModel(parent),
            "listeFamillesModel": lambda: ListeFamillesModel(parent),
            "listeReglementsModel": lambda: ListeReglementsModel(parent),
        }

    @Slot()
    def startSession(self) -> None:
        if self._models:
            return
        for name, factory in self._model_factories().items():
            model = factory()
            self._models[name] = model
            self._engine.rootContext().setContextProperty(name, model)

    @Slot()
    def endSession(self) -> None:
        if not self._models:
            self._unsaved_changes_manager.reset()
            return
        models = list(self._models.items())
        self._models = {}
        for name, _model in models:
            self._engine.rootContext().setContextProperty(name, None)
        for _name, model in reversed(models):
            shutdown = getattr(model, "shutdown", None)
            if callable(shutdown):
                shutdown()
            model.deleteLater()
        self._unsaved_changes_manager.reset()

    @Slot()
    def shutdown(self) -> None:
        self.endSession()


def run_application(argv: list[str]) -> int:
    app = QGuiApplication(argv)
    app.setApplicationName("Azenz")
    app.setOrganizationName("LakSoftware")
    engine = QQmlApplicationEngine()
    connection_monitor = DatabaseConnectionMonitor(engine)
    user_session = UserSession()
    unsaved_changes_manager = UnsavedChangesManager(engine)
    session_lifecycle = SessionLifecycle(engine, user_session, unsaved_changes_manager)
    app.aboutToQuit.connect(session_lifecycle.shutdown)
    app.aboutToQuit.connect(connection_monitor.shutdown)
    engine.rootContext().setContextProperty("unsavedChangesManager", unsaved_changes_manager)
    model = LoginModel(engine, user_session=user_session)
    engine.addImportPath(str(PROJECT_ROOT))
    engine.addImportPath(str(QML_DIR))
    engine.rootContext().setContextProperty("loginModel", model)
    engine.rootContext().setContextProperty("sessionLifecycle", session_lifecycle)
    engine.rootContext().setContextProperty("databaseConnectionMonitor", connection_monitor)
    app.aboutToQuit.connect(model.shutdown)
    engine.load(QUrl.fromLocalFile(str(QML_DIR / "App.qml")))
    if not engine.rootObjects():
        raise RuntimeError("Unable to load the application UI")
    connection_monitor.start()
    get_logger(__name__).info("Azenz started successfully")
    return app.exec()
