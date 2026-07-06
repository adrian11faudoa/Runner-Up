"""Initial schema
Revision ID: 001
Revises:
Create Date: 2025-01-01
"""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "001"
down_revision = None
branch_labels = None
depends_on = None

def upgrade():
    op.create_table("users",
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("email", sa.String(255), nullable=False),
        sa.Column("username", sa.String(50), nullable=True),
        sa.Column("hashed_password", sa.String(255), nullable=True),
        sa.Column("display_name", sa.String(100), nullable=True),
        sa.Column("bio", sa.Text(), nullable=True),
        sa.Column("avatar_url", sa.String(500), nullable=True),
        sa.Column("google_id", sa.String(100), nullable=True),
        sa.Column("apple_id", sa.String(100), nullable=True),
        sa.Column("age", sa.Integer(), nullable=True),
        sa.Column("weight_kg", sa.Float(), nullable=True),
        sa.Column("height_cm", sa.Float(), nullable=True),
        sa.Column("gender", sa.String(20), nullable=True),
        sa.Column("units_metric", sa.Boolean(), default=True),
        sa.Column("visibility", sa.String(20), default="public"),
        sa.Column("voice_coaching_enabled", sa.Boolean(), default=True),
        sa.Column("auto_pause_enabled", sa.Boolean(), default=True),
        sa.Column("gdpr_consent", sa.Boolean(), default=False),
        sa.Column("gdpr_consent_date", sa.DateTime(timezone=True), nullable=True),
        sa.Column("ad_consent", sa.Boolean(), default=False),
        sa.Column("analytics_consent", sa.Boolean(), default=True),
        sa.Column("data_deleted", sa.Boolean(), default=False),
        sa.Column("subscription_tier", sa.String(20), default="free"),
        sa.Column("stripe_customer_id", sa.String(100), nullable=True),
        sa.Column("total_workouts", sa.Integer(), default=0),
        sa.Column("total_distance_km", sa.Float(), default=0),
        sa.Column("total_duration_seconds", sa.Integer(), default=0),
        sa.Column("total_calories", sa.Integer(), default=0),
        sa.Column("vo2max_estimate", sa.Float(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True), onupdate=sa.func.now()),
        sa.Column("last_active_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("is_active", sa.Boolean(), default=True),
        sa.Column("is_verified", sa.Boolean(), default=False),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("email"), sa.UniqueConstraint("username"),
        sa.UniqueConstraint("google_id"), sa.UniqueConstraint("apple_id"),
        sa.UniqueConstraint("stripe_customer_id"),
    )
    op.create_index("idx_users_email", "users", ["email"])

    op.create_table("workouts",
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("activity_type", sa.String(30), nullable=False),
        sa.Column("status", sa.String(20), default="in_progress"),
        sa.Column("title", sa.String(200), nullable=True),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column("distance_km", sa.Float(), default=0),
        sa.Column("duration_seconds", sa.Integer(), default=0),
        sa.Column("avg_pace_min_per_km", sa.Float(), nullable=True),
        sa.Column("avg_speed_kmh", sa.Float(), nullable=True),
        sa.Column("max_speed_kmh", sa.Float(), nullable=True),
        sa.Column("calories", sa.Integer(), default=0),
        sa.Column("elevation_gain_m", sa.Float(), default=0),
        sa.Column("elevation_loss_m", sa.Float(), default=0),
        sa.Column("max_elevation_m", sa.Float(), nullable=True),
        sa.Column("avg_heart_rate", sa.Integer(), nullable=True),
        sa.Column("max_heart_rate", sa.Integer(), nullable=True),
        sa.Column("steps", sa.Integer(), nullable=True),
        sa.Column("avg_cadence", sa.Float(), nullable=True),
        sa.Column("gps_track", postgresql.JSONB(), nullable=True),
        sa.Column("laps", postgresql.JSONB(), nullable=True),
        sa.Column("start_lat", sa.Float(), nullable=True),
        sa.Column("start_lng", sa.Float(), nullable=True),
        sa.Column("end_lat", sa.Float(), nullable=True),
        sa.Column("end_lng", sa.Float(), nullable=True),
        sa.Column("visibility", sa.String(20), default="public"),
        sa.Column("likes_count", sa.Integer(), default=0),
        sa.Column("comments_count", sa.Integer(), default=0),
        sa.Column("ai_summary", sa.Text(), nullable=True),
        sa.Column("training_load", sa.Float(), nullable=True),
        sa.Column("recovery_time_hours", sa.Integer(), nullable=True),
        sa.Column("device_id", sa.String(100), nullable=True),
        sa.Column("local_id", sa.String(100), nullable=True),
        sa.Column("synced_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("ended_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True), onupdate=sa.func.now()),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("idx_workouts_user_started", "workouts", ["user_id", "started_at"])
    op.create_index("idx_workouts_activity", "workouts", ["activity_type"])

    for tbl_sql in [
        """CREATE TABLE subscriptions (id UUID PRIMARY KEY, user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, tier VARCHAR(20) NOT NULL, status VARCHAR(20) DEFAULT 'active', stripe_subscription_id VARCHAR(100) UNIQUE, stripe_price_id VARCHAR(100), current_period_start TIMESTAMPTZ, current_period_end TIMESTAMPTZ, cancel_at_period_end BOOLEAN DEFAULT FALSE, cancelled_at TIMESTAMPTZ, trial_start TIMESTAMPTZ, trial_end TIMESTAMPTZ, created_at TIMESTAMPTZ DEFAULT NOW(), updated_at TIMESTAMPTZ)""",
        """CREATE TABLE user_follows (follower_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, followed_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, created_at TIMESTAMPTZ DEFAULT NOW(), PRIMARY KEY (follower_id, followed_id))""",
        """CREATE TABLE workout_likes (user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, workout_id UUID NOT NULL REFERENCES workouts(id) ON DELETE CASCADE, created_at TIMESTAMPTZ DEFAULT NOW(), PRIMARY KEY (user_id, workout_id))""",
        """CREATE TABLE workout_comments (id UUID PRIMARY KEY, workout_id UUID NOT NULL REFERENCES workouts(id) ON DELETE CASCADE, user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, content TEXT NOT NULL, created_at TIMESTAMPTZ DEFAULT NOW())""",
        """CREATE TABLE challenges (id UUID PRIMARY KEY, title VARCHAR(200) NOT NULL, description TEXT, activity_type VARCHAR(30), goal_type VARCHAR(50) NOT NULL, goal_value FLOAT NOT NULL, starts_at TIMESTAMPTZ NOT NULL, ends_at TIMESTAMPTZ NOT NULL, is_active BOOLEAN DEFAULT TRUE, badge_icon VARCHAR(100), badge_color VARCHAR(20), created_at TIMESTAMPTZ DEFAULT NOW())""",
        """CREATE TABLE challenge_participants (challenge_id UUID NOT NULL REFERENCES challenges(id) ON DELETE CASCADE, user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, progress FLOAT DEFAULT 0, completed BOOLEAN DEFAULT FALSE, completed_at TIMESTAMPTZ, joined_at TIMESTAMPTZ DEFAULT NOW(), PRIMARY KEY (challenge_id, user_id))""",
        """CREATE TABLE achievements (id UUID PRIMARY KEY, key VARCHAR(100) UNIQUE NOT NULL, title VARCHAR(200) NOT NULL, description TEXT, icon VARCHAR(100), category VARCHAR(50))""",
        """CREATE TABLE user_achievements (user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, achievement_id UUID NOT NULL REFERENCES achievements(id), earned_at TIMESTAMPTZ DEFAULT NOW(), workout_id UUID REFERENCES workouts(id), PRIMARY KEY (user_id, achievement_id))""",
        """CREATE TABLE training_plans (id UUID PRIMARY KEY, user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, title VARCHAR(200) NOT NULL, goal VARCHAR(200), weeks INTEGER NOT NULL, plan_data JSONB NOT NULL, is_active BOOLEAN DEFAULT TRUE, ai_generated BOOLEAN DEFAULT FALSE, created_at TIMESTAMPTZ DEFAULT NOW())""",
        """CREATE TABLE refresh_tokens (id UUID PRIMARY KEY, user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, token_hash VARCHAR(255) UNIQUE NOT NULL, device_id VARCHAR(100), expires_at TIMESTAMPTZ NOT NULL, created_at TIMESTAMPTZ DEFAULT NOW(), revoked BOOLEAN DEFAULT FALSE)""",
        """CREATE TABLE sync_queue (id UUID PRIMARY KEY, user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, device_id VARCHAR(100) NOT NULL, entity_type VARCHAR(50) NOT NULL, entity_id VARCHAR(100) NOT NULL, operation VARCHAR(20) NOT NULL, payload JSONB, synced BOOLEAN DEFAULT FALSE, created_at TIMESTAMPTZ DEFAULT NOW(), synced_at TIMESTAMPTZ)""",
    ]:
        op.execute(tbl_sql)

def downgrade():
    for t in ["sync_queue","refresh_tokens","training_plans","user_achievements","achievements","challenge_participants","challenges","workout_comments","workout_likes","user_follows","subscriptions","workouts","users"]:
        op.execute(f"DROP TABLE IF EXISTS {t} CASCADE")
