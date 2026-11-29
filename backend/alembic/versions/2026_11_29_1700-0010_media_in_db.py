"""Report photos in the database: the media_files table.

Revision ID: 0010
Revises: 0009
Create Date: 2026-11-29

- media_files: the bytes behind each `/media/<path>` URL (before this, files on the
  server's disk, lost when the container was replaced). `path` is the URL without
  "/media/", so report_photos.url doesn't change. Existing files are copied in with
  `scripts/import_media.py`.
- A trigger on report_photos deletes a photo's file when the photo row goes, whatever
  deletes it: the photo itself, its report (cascade) or its author's account (cascade).
  It runs in the same transaction, so no orphan files are left behind.
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0010"
down_revision: str | None = "0009"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

NOW = sa.text("now()")


def upgrade() -> None:
    op.create_table(
        "media_files",
        sa.Column("path", sa.Text(), nullable=False),
        sa.Column("content", sa.LargeBinary(), nullable=False),
        sa.Column("content_type", sa.Text(), nullable=False),
        sa.Column("size", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=NOW, nullable=False),
        sa.PrimaryKeyConstraint("path", name="pk_media_files"),
        sa.CheckConstraint("size > 0", name="ck_media_files_size_positive"),
    )
    # JPEGs are already compressed: store them out of line without trying to compress again.
    op.execute("ALTER TABLE media_files ALTER COLUMN content SET STORAGE EXTERNAL")

    op.execute(
        """
        CREATE FUNCTION delete_report_photo_media() RETURNS trigger
        LANGUAGE plpgsql AS $$
        BEGIN
            IF starts_with(OLD.url, '/media/') THEN
                DELETE FROM media_files WHERE path = substr(OLD.url, length('/media/') + 1);
            END IF;
            RETURN NULL;
        END
        $$
        """
    )
    op.execute(
        """
        CREATE TRIGGER report_photos_delete_media
        AFTER DELETE ON report_photos
        FOR EACH ROW EXECUTE FUNCTION delete_report_photo_media()
        """
    )


def downgrade() -> None:
    op.execute("DROP TRIGGER report_photos_delete_media ON report_photos")
    op.execute("DROP FUNCTION delete_report_photo_media()")
    op.drop_table("media_files")
