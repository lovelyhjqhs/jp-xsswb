#!/usr/bin/env python3
"""Bind the JP domain to the new BaoTa Node project and Git repository."""

from __future__ import annotations

import json
import sys
from urllib.parse import urlsplit

sys.path.insert(0, "/www/server/panel/class")
import public  # type: ignore


SITE_NAME = "jp.classout.asia"
REPO_URL = "https://github.com/lovelyhjqhs/jp-xsswb.git"


def main() -> None:
    site = public.M("sites").where("name=?", (SITE_NAME,)).find()
    template = public.M("sites").where("name=?", ("www_classout_asia",)).find()
    if not site or not template:
        raise SystemExit("JP or template BaoTa site not found")

    config = json.loads(template["project_config"])
    config.update(
        {
            "project_name": "jp_classout_asia",
            "pm2_name": "",
            "add_type": None,
            "watch": False,
            "cluster": 1,
            "project_cwd": "/www/wwwroot/jp.classout.asia",
            "project_file": "",
            "project_script": "start:backend",
            "project_args": "",
            "project_type": "nodejs",
            "config_file": "",
            "config_body": "",
            "env": "",
            "bind_extranet": 1,
            "domains": ["jp.classout.asia:80"],
            "is_power_on": "true",
            "run_user": "www",
            "max_memory_limit": "1024",
            "nodejs_version": "v26.15.0",
            "port": 3001,
            "log_path": "/www/wwwlogs/nodejs",
            "pkg_manager": "npm",
        }
    )
    public.M("sites").where("id=?", (site["id"],)).update(
        {
            "project_type": "Node",
            "project_config": json.dumps(config, ensure_ascii=False),
            "status": 1,
        }
    )

    git = public.M("git_manager").where("type='site' and type_parm=?", (SITE_NAME,)).find()
    if not git:
        raise SystemExit("BaoTa Git manager record not found")
    webhook_url = f"https://{SITE_NAME}/hook?{urlsplit(git['webhook_url']).query}"
    public.M("git_manager").where("id=?", (git["id"],)).update(
        {
            "repo_url": REPO_URL,
            "branch": "main",
            "deploy_script": "bash scripts/deploy-baota.sh",
            "webhook_url": webhook_url,
            "args": "{}",
        }
    )
    print(f"BaoTa site {SITE_NAME} is now a Node project on port 3001")
    print(f"Git source: {REPO_URL}")
    print(f"Webhook: {webhook_url}")


if __name__ == "__main__":
    main()
