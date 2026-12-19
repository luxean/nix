import argparse
import os
from pathlib import Path
import subprocess


def git(directory, *arguments):
    return subprocess.check_output(["git", "-C", directory, *arguments])


def pull_requests():
    rows = subprocess.check_output(
        [
            "gh", "api", "--hostname", "github.com", "--paginate",
            "repos/luxean/nix/pulls?state=all&per_page=100",
            "--jq",
            '.[] | select(.head.repo.full_name == "luxean/nix" and '
            '(.state == "open" or (.base.ref == "main" and .merged_at != null))) | '
            '[.state, .head.ref, .head.sha] | @tsv',
        ],
        text=True,
    )
    merged = set()
    open_branches = set()
    for row in rows.splitlines():
        state, branch, revision = row.split("\t")
        if state == "open":
            open_branches.add(branch)
        elif state == "closed":
            merged.add((branch, revision))
    return merged, open_branches


def working_directories():
    directories = set()
    for link in Path("/proc").glob("[0-9]*/cwd"):
        try:
            directories.add(Path(os.readlink(link)))
        except (FileNotFoundError, PermissionError, ProcessLookupError):
            continue
    return directories


def clean_merged_worktrees(repository, apply):
    origin = git(repository, "config", "--get", "remote.origin.url").decode().strip()
    if origin.removesuffix(".git") not in {
        "git@github.com:luxean/nix",
        "https://github.com/luxean/nix",
        "ssh://git@github.com/luxean/nix",
    }:
        raise SystemExit(f"Unexpected origin for {repository}")

    records = git(repository, "worktree", "list", "--porcelain", "-z")
    merged, open_branches = pull_requests()
    in_use = working_directories()
    removal_failed = False
    for record in os.fsdecode(records).split("\0\0"):
        fields = dict(field.split(" ", 1) if " " in field else (field, "")
                      for field in record.split("\0") if field)
        branch = fields.get("branch", "").removeprefix("refs/heads/")
        revision = fields.get("HEAD", "")
        if branch in open_branches or (branch, revision) not in merged:
            continue
        if "locked" in fields or "prunable" in fields:
            continue

        directory = Path(fields["worktree"])
        if directory == repository or any(cwd.is_relative_to(directory) for cwd in in_use):
            continue
        status = git(directory, "--no-optional-locks", "status", "--porcelain=v2", "-z",
                     "--branch", "--untracked-files=all", "--ignored=matching")
        entries = os.fsdecode(status).split("\0")
        if f"# branch.oid {revision}" not in entries or f"# branch.head {branch}" not in entries:
            continue
        if any(entry and not entry.startswith("# ") for entry in entries):
            continue

        if not apply:
            print(f"Would remove {directory}")
        elif subprocess.run(["git", "-C", repository, "worktree", "remove", directory]).returncode:
            removal_failed = True
        else:
            print(f"Removed {directory}")
    return int(removal_failed)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Preview cleanup of merged Nix worktrees")
    parser.add_argument("repository", type=Path)
    parser.add_argument("--apply", action="store_true", help="Remove the worktrees")
    args = parser.parse_args()
    raise SystemExit(clean_merged_worktrees(args.repository.resolve(), args.apply))
