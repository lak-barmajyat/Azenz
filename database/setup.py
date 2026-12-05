"""Shared first-time setup, invoked automatically in development or via `init`."""

import getpass
import re
import sys
from pathlib import Path

import bcrypt
from sqlalchemy import Table, select
from sqlalchemy.engine import Connection
from sqlalchemy.orm import Session

from database.engine import (
    check_database_connection,
    database,
    provision_database,
    provisioning_required,
)
from database.migrations.runner import run_migrations
from database.models import Base, PUtilisateurs
from database.models.p_utilisateurs import PUtilisateursRole
from services.config import DatabaseConfig, load_config
from services.logger import get_logger, setup_logging

DEMO_DATA_FILE = Path(__file__).parent / "schema" / "azenz_commercial_demo.sql"
_INSERT_PATTERN = re.compile(
    r"INSERT INTO `(?P<table>[a-z_]+)`\s*\((?P<columns>[^)]+)\)\s*VALUES\b"
)
_DEMO_IDENTITY_COLUMNS = {
    "d_mouvements_stock": (
        "article_id",
        "document_id",
        "document_ligne_id",
        "type_mouvement",
        "date_mouvement",
    )
}


def _split_sql(sql: str) -> list[str]:
    """Read our INSERT fixture, respecting quotes and SQL comments."""
    statements: list[str] = []
    buffer: list[str] = []
    quote: str | None = None
    index = 0
    while index < len(sql):
        char = sql[index]
        following = sql[index + 1 : index + 2]
        if quote:
            buffer.append(char)
            if char == "\\" and following:
                index += 1
                buffer.append(following)
            elif char == quote:
                if following == quote:
                    index += 1
                    buffer.append(following)
                else:
                    quote = None
        elif char in {"'", '"', "`"}:
            quote = char
            buffer.append(char)
        elif char == "#" or (
            sql[index : index + 2] == "--" and (index + 2 == len(sql) or sql[index + 2].isspace())
        ):
            end = sql.find("\n", index)
            index = len(sql) if end == -1 else end
            buffer.append(" ")
        elif sql[index : index + 2] == "/*":
            end = sql.find("*/", index + 2)
            if end == -1:
                raise ValueError("Unterminated SQL comment in demo file")
            index = end + 1
            buffer.append(" ")
        elif char == ";":
            if statement := "".join(buffer).strip():
                statements.append(statement)
            buffer.clear()
        else:
            buffer.append(char)
        index += 1
    if quote:
        raise ValueError("Unterminated SQL string in demo file")
    if statement := "".join(buffer).strip():
        statements.append(statement)
    return statements


def _demo_statements() -> list[str]:
    statements = _split_sql(DEMO_DATA_FILE.read_text(encoding="utf-8-sig"))
    for statement in statements:
        match = _INSERT_PATTERN.match(statement)
        if not match or match["table"] not in Base.metadata.tables:
            raise ValueError("Demo file must contain only INSERTs into application tables")
        table = Base.metadata.tables[match["table"]]
        columns = re.findall(r"`([a-z_]+)`", match["columns"])
        if not columns or any(column not in table.c for column in columns):
            raise ValueError("Demo INSERT contains an unknown application column")
    return statements


def _upsert_statement(statement: str) -> str:
    match = _INSERT_PATTERN.match(statement)
    if match is None:
        raise ValueError("Demo file must contain only INSERTs into application tables")
    columns = re.findall(r"`([a-z_]+)`", match["columns"])
    update_columns = [column for column in columns if column != "id"]
    if not update_columns:
        raise ValueError("Demo INSERT must contain at least one non-ID column")
    assignments = ", ".join(f"`{column}` = VALUES(`{column}`)" for column in update_columns)
    return f"{statement} ON DUPLICATE KEY UPDATE {assignments}"


def _statement_columns(statement: str) -> tuple[str, ...]:
    match = _INSERT_PATTERN.match(statement)
    if match is None:
        raise ValueError("Demo file must contain only INSERTs into application tables")
    return tuple(re.findall(r"`([a-z_]+)`", match["columns"]))


def _staging_statement(statement: str, staging_table: str) -> str:
    match = _INSERT_PATTERN.match(statement)
    if match is None:
        raise ValueError("Demo file must contain only INSERTs into application tables")
    start, end = match.span("table")
    return f"{statement[:start]}{staging_table}{statement[end:]}"


def _identity_columns(table: Table) -> tuple[str, ...]:
    if columns := _DEMO_IDENTITY_COLUMNS.get(table.name):
        return columns
    unique_indexes = sorted(
        (index for index in table.indexes if index.unique), key=lambda index: index.name or ""
    )
    if unique_indexes:
        return tuple(column.name for column in unique_indexes[0].columns)
    return ("id",)


def _staging_table_name(table: Table) -> str:
    return f"_azenz_demo_{table.name}"


def _prepare_staging_tables(
    connection: Connection, statements: list[str]
) -> dict[str, tuple[str, ...]]:
    fixture_columns: dict[str, tuple[str, ...]] = {}
    for statement in statements:
        match = _INSERT_PATTERN.match(statement)
        if match is None:
            raise ValueError("Demo file must contain only INSERTs into application tables")
        table_name = match["table"]
        columns = _statement_columns(statement)
        if previous_columns := fixture_columns.get(table_name):
            if previous_columns != columns:
                raise ValueError(f"Demo INSERT columns differ for table {table_name}")
        else:
            fixture_columns[table_name] = columns
            staging_table = _staging_table_name(Base.metadata.tables[table_name])
            connection.exec_driver_sql(
                f"CREATE TEMPORARY TABLE `{staging_table}` LIKE `{table_name}`"
            )
            connection.exec_driver_sql(
                f"ALTER TABLE `{staging_table}` "
                "ADD COLUMN `_fixture_id` BIGINT UNSIGNED NULL, "
                "ADD COLUMN `_matched` TINYINT(1) NOT NULL DEFAULT 0"
            )
        staging_table = _staging_table_name(Base.metadata.tables[table_name])
        connection.exec_driver_sql(_staging_statement(statement, staging_table).replace("%", "%%"))

    for table_name in fixture_columns:
        staging_table = _staging_table_name(Base.metadata.tables[table_name])
        connection.exec_driver_sql(f"UPDATE `{staging_table}` SET `_fixture_id` = `id`")
    return fixture_columns


def _remap_staging_foreign_keys(
    connection: Connection, table: Table, staged_tables: set[str]
) -> None:
    staging_table = _staging_table_name(table)
    for constraint in table.foreign_key_constraints:
        elements = list(constraint.elements)
        if len(elements) != 1:
            raise ValueError(f"Composite demo foreign key is not supported: {constraint.name}")
        element = elements[0]
        parent_table = element.column.table
        if parent_table.name not in staged_tables:
            continue
        child_column = element.parent.name
        parent_column = element.column.name
        if parent_column != "id":
            raise ValueError(f"Non-ID demo foreign key is not supported: {constraint.name}")
        parent_staging_table = _staging_table_name(parent_table)
        connection.exec_driver_sql(
            f"UPDATE `{staging_table}` AS child "
            f"JOIN `{parent_staging_table}` AS parent "
            f"ON child.`{child_column}` = parent.`_fixture_id` "
            f"SET child.`{child_column}` = parent.`id`"
        )


def _assign_staging_ids(connection: Connection, table: Table) -> None:
    staging_table = _staging_table_name(table)
    identity_columns = _identity_columns(table)
    identity_match = " AND ".join(
        f"target.`{column}` <=> fixture.`{column}`" for column in identity_columns
    )
    maximum_target_id = int(
        connection.exec_driver_sql(
            f"SELECT COALESCE(MAX(`id`), 0) FROM `{table.name}`"
        ).scalar_one()
    )
    maximum_fixture_id = int(
        connection.exec_driver_sql(
            f"SELECT COALESCE(MAX(`_fixture_id`), 0) FROM `{staging_table}`"
        ).scalar_one()
    )
    temporary_base = maximum_target_id + maximum_fixture_id + 1
    connection.exec_driver_sql(
        f"UPDATE `{staging_table}` SET `id` = `_fixture_id` + {temporary_base}"
    )
    connection.exec_driver_sql(
        f"UPDATE `{staging_table}` AS fixture "
        f"JOIN `{table.name}` AS target ON {identity_match} "
        "SET fixture.`id` = target.`id`, fixture.`_matched` = 1"
    )

    occupied_ids = {
        int(row[0])
        for row in connection.exec_driver_sql(
            f"SELECT target.`id` FROM `{table.name}` AS target "
            f"JOIN `{staging_table}` AS fixture ON target.`id` = fixture.`_fixture_id`"
        )
    }
    assigned_ids = {
        int(row[0])
        for row in connection.exec_driver_sql(
            f"SELECT `id` FROM `{staging_table}` WHERE `_matched` = 1"
        )
    }
    next_id = max({maximum_target_id, maximum_fixture_id, *assigned_ids})
    unmatched_fixture_ids: list[int] = [
        int(row[0])
        for row in connection.exec_driver_sql(
            f"SELECT `_fixture_id` FROM `{staging_table}` "
            "WHERE `_matched` = 0 ORDER BY `_fixture_id`"
        )
    ]
    for fixture_id in unmatched_fixture_ids:
        if fixture_id not in occupied_ids and fixture_id not in assigned_ids:
            assigned_id = fixture_id
        else:
            next_id += 1
            while next_id in occupied_ids or next_id in assigned_ids:
                next_id += 1
            assigned_id = next_id
        assigned_ids.add(assigned_id)
        connection.exec_driver_sql(
            f"UPDATE `{staging_table}` SET `id` = {assigned_id} WHERE `_fixture_id` = {fixture_id}"
        )


def _upsert_staging_table(
    connection: Connection, table: Table, fixture_columns: tuple[str, ...]
) -> None:
    staging_table = _staging_table_name(table)
    quoted_columns = ", ".join(f"`{column}`" for column in fixture_columns)
    update_columns = [column for column in fixture_columns if column != "id"]
    assignments = ", ".join(f"`{column}` = VALUES(`{column}`)" for column in update_columns)
    connection.exec_driver_sql(
        f"INSERT INTO `{table.name}` ({quoted_columns}) "
        f"SELECT {quoted_columns} FROM `{staging_table}` "
        f"ON DUPLICATE KEY UPDATE {assignments}"
    )


def _require_demo_database(connection: Connection) -> None:
    marker = connection.scalar(select(PUtilisateurs.nom_utilisateur).where(PUtilisateurs.id == 1))
    if marker != "demo.admin":
        raise RuntimeError("The target is not a recognized demo database; no data changed")


def load_demo_data() -> None:
    statements = _demo_statements()
    with database.engine.begin() as connection:
        for table in Base.metadata.sorted_tables:
            if connection.execute(select(table.c.id).limit(1)).first() is not None:
                raise RuntimeError("Demo import requires empty application tables; no data changed")
        for statement in statements:
            # The fixture is SQL, not SQLAlchemy bind syntax (literal ':' must stay literal).
            connection.exec_driver_sql(statement.replace("%", "%%"))


def update_demo_data() -> None:
    statements = _demo_statements()
    with database.engine.begin() as connection:
        _require_demo_database(connection)
        fixture_columns: dict[str, tuple[str, ...]] = {}
        try:
            fixture_columns = _prepare_staging_tables(connection, statements)
            staged_tables = set(fixture_columns)
            for table in Base.metadata.sorted_tables:
                if table.name not in fixture_columns:
                    continue
                _remap_staging_foreign_keys(connection, table, staged_tables)
                _assign_staging_ids(connection, table)
                _upsert_staging_table(connection, table, fixture_columns[table.name])
        finally:
            for table_name in fixture_columns:
                staging_table = _staging_table_name(Base.metadata.tables[table_name])
                connection.exec_driver_sql(f"DROP TEMPORARY TABLE IF EXISTS `{staging_table}`")


def manager_exists() -> bool:
    with Session(database.engine) as session:
        return (
            session.scalar(
                select(PUtilisateurs.id)
                .where(PUtilisateurs.role == PUtilisateursRole.MANAGER)
                .limit(1)
            )
            is not None
        )


def ensure_manager() -> None:
    if manager_exists():
        return
    print("Create the first Manager application account (separate from the MySQL user).")
    while True:
        username = input("Manager username [admin]: ").strip() or "admin"
        if len(username) > 100:
            print("Username must be at most 100 characters.")
            continue
        with Session(database.engine) as session:
            if (
                session.scalar(
                    select(PUtilisateurs.id).where(PUtilisateurs.nom_utilisateur == username)
                )
                is not None
            ):
                print("That username already exists; choose another. Existing users are unchanged.")
                continue
        break
    while True:
        email = input("Manager email: ").strip()
        if "@" in email and len(email) <= 255:
            break
        print("Enter an email address (at most 255 characters).")
    while True:
        password = getpass.getpass("Manager password: ")
        if not password or len(password.encode("utf-8")) > 72:
            print("Password must contain 1–72 UTF-8 bytes.")
            continue
        if password == getpass.getpass("Confirm Manager password: "):
            break
        print("Passwords do not match.")
    password_hash = bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt()).decode("ascii")
    with Session(database.engine) as session, session.begin():
        session.add(
            PUtilisateurs(
                nom_utilisateur=username,
                email=email,
                mot_de_passe_hash=password_hash,
                role=PUtilisateursRole.MANAGER,
                actif=1,
            )
        )


def initialize_database(config: DatabaseConfig) -> None:
    created = False
    if provisioning_required(config):
        print("Database/account setup is required. Administrator credentials are not saved.")
        admin_user = input("MySQL administrator [root]: ").strip() or "root"
        admin_password = getpass.getpass("MySQL administrator password (empty for socket auth): ")
        socket = ""
        if config.host in {"localhost", "127.0.0.1", "::1"} and not admin_password:
            socket = input("Administrator Unix socket path (Enter for TCP): ").strip()
        default_host = "localhost" if config.host in {"localhost", "127.0.0.1", "::1"} else ""
        account_host = (
            input(f"Application MySQL account host [{default_host}]: ").strip() or default_host
        )
        if not account_host:
            raise ValueError(
                "Specify the client host allowed to connect to the application account"
            )
        created = provision_database(
            config, admin_user, admin_password, account_host=account_host, socket=socket
        )
        del admin_password
    database.setup(config)
    check_database_connection()
    run_migrations()
    if created and input("Import optional demo data? [y/N]: ").strip().lower() in {"y", "yes"}:
        load_demo_data()
    ensure_manager()


def main() -> int:
    setup_logging()
    logger = get_logger(__name__)
    arguments = sys.argv[1:]
    if arguments not in (["init"], ["update-demo-data"]):
        print("Usage: python -m database.setup {init|update-demo-data}", file=sys.stderr)
        return 2
    try:
        config = load_config(interactive=True)
        if arguments == ["init"]:
            initialize_database(config.database)
            logger.info("Database setup completed successfully")
        else:
            if config.environment != "development":
                raise RuntimeError("Demo data updates are only allowed in development")
            target = f"{config.database.host}:{config.database.port}/{config.database.name}"
            print(f"Target database: {target}")
            print("Matching fixture rows will be overwritten; extra database rows are preserved.")
            confirmation = input(f"Type {config.database.name!r} to update this database: ").strip()
            if confirmation != config.database.name:
                print("Demo data update cancelled; no data changed.")
                return 0
            database.setup(config.database)
            check_database_connection()
            update_demo_data()
            print("Demo data updated successfully.")
            logger.info("Demo data updated successfully")
        return 0
    except (EOFError, KeyboardInterrupt):
        logger.info("Database setup cancelled; run the init command again to resume")
        return 1
    except Exception as error:
        logger.error(
            "Database setup failed: %s. See the log for details.",
            (str(error).splitlines() or [type(error).__name__])[0],
            exc_info=True,
        )
        return 1
    finally:
        database.close()


if __name__ == "__main__":
    sys.exit(main())
