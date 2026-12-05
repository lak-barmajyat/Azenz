"""Drop the redundant article description column.

Revision ID: 2b09f3f37469
Revises: 0001
"""

import sqlalchemy as sa
from alembic import op

revision = "2b09f3f37469"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.drop_column("d_articles", "description")


def downgrade() -> None:
    op.add_column("d_articles", sa.Column("description", sa.Text(), nullable=True))
