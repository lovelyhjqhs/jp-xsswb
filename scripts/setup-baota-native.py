#!/usr/bin/env python3
"""Create an isolated MySQL database and backend .env for BaoTa-native deployment."""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
from urllib.parse import quote, unquote, urlsplit


def read_env(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in {"'", '"'}:
            value = value[1:-1]
        values[key.strip()] = value
    return values


def sql_quote(value: str) -> str:
    return "'" + value.replace("\\", "\\\\").replace("'", "''") + "'"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-env", default="/www/wwwroot/www.classout.asia/backend/.env")
    parser.add_argument("--database", default="campus_lostfound_jp")
    parser.add_argument("--site-url", default="https://jp.classout.asia")
    parser.add_argument("--port", type=int, default=3001)
    args = parser.parse_args()

    project_root = Path(__file__).resolve().parent.parent
    source_env = Path(args.source_env)
    if not source_env.is_file():
        raise SystemExit(f"Source env not found: {source_env}")

    source = read_env(source_env)
    db_url = urlsplit(source["DATABASE_URL"])
    db_user = unquote(db_url.username or "")
    db_password = unquote(db_url.password or "")
    db_host = db_url.hostname or "127.0.0.1"
    db_port = db_url.port or 3306
    if not db_user or not db_password or not args.database.replace("_", "").isalnum():
        raise SystemExit("Invalid database source or target database name")

    sys.path.insert(0, "/www/server/panel/class")
    import public  # type: ignore

    root_password = public.M("config").where("id=?", (1,)).getField("mysql_root")
    statements = [
        f"CREATE DATABASE IF NOT EXISTS `{args.database}` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;",
        f"CREATE USER IF NOT EXISTS {sql_quote(db_user)}@'127.0.0.1' IDENTIFIED BY {sql_quote(db_password)};",
        f"ALTER USER {sql_quote(db_user)}@'127.0.0.1' IDENTIFIED BY {sql_quote(db_password)};",
        f"GRANT ALL PRIVILEGES ON `{args.database}`.* TO {sql_quote(db_user)}@'127.0.0.1';",
        "FLUSH PRIVILEGES;",
    ]
    result = subprocess.run(
        ["mysql", "-uroot", "--default-character-set=utf8mb4"],
        input="\n".join(statements),
        text=True,
        env={**os.environ, "MYSQL_PWD": root_password},
        capture_output=True,
    )
    if result.returncode != 0:
        detail = result.stderr.strip().splitlines()[-1] if result.stderr.strip() else "mysql failed"
        raise SystemExit(detail)

    target_url = (
        f"mysql://{quote(db_user, safe='')}:{quote(db_password, safe='')}"
        f"@{db_host}:{db_port}/{args.database}"
    )
    target = {
        key: value
        for key, value in source.items()
        if not key.startswith("ADMIN_") and key not in {"DATABASE_URL", "PORT", "PUBLIC_SITE_URL", "TRUST_PROXY"}
    }
    target.update(
        {
            "DATABASE_URL": target_url,
            "NODE_ENV": "production",
            "PORT": str(args.port),
            "PUBLIC_SITE_URL": args.site_url,
            "TRUST_PROXY": "1",
            "UPLOAD_DIR": "uploads",
            "PRIVATE_UPLOAD_DIR": "private-uploads",
        }
    )

    env_path = project_root / "backend" / ".env"
    env_path.write_text(
        "\n".join(f"{key}={json.dumps(str(value), ensure_ascii=False)}" for key, value in target.items()) + "\n",
        encoding="utf-8",
    )
    os.chmod(env_path, 0o600)
    print(f"Database ready: {args.database}")
    print(f"Backend env ready: {env_path} ({len(target)} keys)")
    print(f"Backend port: {args.port}")


if __name__ == "__main__":
    main()
