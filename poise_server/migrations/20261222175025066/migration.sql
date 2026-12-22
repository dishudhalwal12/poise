BEGIN;

--
-- ACTION CREATE TABLE
--
CREATE TABLE "pose_template" (
    "id" bigserial PRIMARY KEY,
    "title" text NOT NULL,
    "category" text NOT NULL,
    "imageUrl" text NOT NULL,
    "anglesJson" text NOT NULL,
    "createdByUserId" text,
    "createdAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE INDEX "pose_template_category_idx" ON "pose_template" USING btree ("category");
CREATE INDEX "pose_template_created_at_idx" ON "pose_template" USING btree ("createdAt");


--
-- MIGRATION VERSION FOR poise
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('poise', '20261222175025066', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261222175025066', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20261016112037532', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112037532', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_idp
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_idp', '20261125164232178', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261125164232178', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_core
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_core', '20261016112140362', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112140362', "timestamp" = now();


COMMIT;
