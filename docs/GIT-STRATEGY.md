# Git strategy: main and release branches

Decided with Dennis on 22 Oct 2026, in force from the PR that adds this page. It lets several versions of the game live at once: the next one on `main`, and each shipped line on its own `release/X.Y` branch where it can still be fixed and rebuilt. `CLAUDE.md` carries the short rules that every thread follows; this page has the reasons, the commands and the settings.

## The shape

| Branch or tag | What it is | Who changes it |
|---|---|---|
| `main` | The integration branch and the next version. Every PR starts here. Its Docker image is `:main`. | PRs, merged by Dennis with a merge commit (no squash) |
| `release/X.Y` (`release/1.0`, later `release/1.1`) | One shipped line. Only fixes after the cut, never features. | Backport PRs and the release PR, merged by Dennis |
| `claude/project-thread-*` and other feature branches | One branch for one piece of work, deleted after the merge. | The thread that owns it |
| `vX.Y.Z`, `vX.Y.Z-rc.N` | A release, on the tip of its `release/X.Y`. Never moved, never deleted. | Dennis only |

```
main      ──●──●──●──●──●──●──●──●──●──●──►   next version (1.1 and on)
                     \
release/1.0           ●──●──●──●──►            fixes only
                         │        │
                      v1.0.0-rc.1 v1.0.0       tags: GitHub Release with the Windows exe
```

## Everyday work

1. A thread opens its PR into `main`. Nothing in the task says otherwise, so `base` is `main`.
2. A thread pushes only its own branch. It never pushes to `main` or a `release/*` branch, and it never creates a tag or a release branch; those are Dennis's, because a tag publishes a build and a branch cut decides what ships.
3. The entry files under `docs/entries/` work as before, one per PR.

## Cutting a release branch

Dennis does it, or tells a thread to (it is his call because the cut decides what ships):

```
git fetch origin --tags
git switch -c release/1.0 origin/main        # or from a tag, if an old version needs a fix: git switch -c release/0.4 v0.4.0
git push -u origin release/1.0
```

Then a small PR on `main` moves its `config/version` to the next line (`1.1.0` after `release/1.0`; nothing after a branch cut from a tag). A branch that is cut from an older commit than the workflows (a `release/0.4` from `v0.4.0`, say) has no `release.yml`, no `tools/check_release_tag.sh` and no `tools/docker/fetch_godot.py` yet: bring them in with the first backport PR (`git checkout origin/main -- .github/workflows/release.yml tools/check_release_tag.sh tools/docker/fetch_godot.py`) before the first tag. That PR also gives the branch this page and the `CLAUDE.md` rules, which a thread reads from the branch it works on. Then run the workflow by hand on the branch (Actions, Release, Run workflow, pick the branch): it builds and keeps the files as an artifact without publishing, which shows whether an older branch still builds in CI before a tag depends on it. That path is untested; the same build ran green on a runner for the pull request that added the workflow.

## A fix for a released line

**Main first, then backport.** The fix lands on `main`, and a second PR carries it to the release branch. That way a fix can not be lost: the next version always has everything the old one got. The backport is the part that costs a little, so it is cut down to one recipe.

1. PR 1 into `main`, as usual. Merge it.
2. PR 2 into `release/X.Y`. A thread has one branch, so it restarts that branch from the release branch once PR 1 is merged (the same move as after any merged PR; a `--force-with-lease` push is fine because the branch holds only merged history):

   ```
   git fetch origin
   git switch -C <the thread's branch> origin/release/1.0
   git cherry-pick -x -m 1 <the merge commit of PR 1 on main>
   git push --force-with-lease -u origin HEAD
   ```

   Open the PR with `base` = `release/1.0`, titled `Backport #N: <title>`, with the original PR's number in the text. `-m 1` takes the PR as it landed on `main` (all its commits as one), and `-x` writes the original commit into the message. If the PR was squashed, leave `-m 1` out. The entry files come along with the cherry-pick, so the backport adds none of its own unless it needed real work (a conflict that took thought is worth a line).
3. A fix that cannot exist on `main` (the code was rewritten there, or the bug is in something that was removed) goes straight into `release/X.Y`, and the PR says "release only, because ..." so nobody forwards it by mistake.
4. A new feature is never backported. If it matters enough, it is a new minor version.

Whoever asks for a fix in a line names the line ("fix this in 1.0"). Without it the fix is for `main` only.

## Making a release

1. A release PR into `release/X.Y` sets `config/version` to `X.Y.Z`. For `1.0.0` it also adds the assembled `docs/LOG.md` and `docs/TOKENS.md` with `git add -f`, as `docs/entries/README.md` says. `tools/check_s13.gd` wants plain `major.minor.patch`, so a release candidate has the number of the release it is a candidate for.
2. Dennis merges it and tags the tip of the release branch:

   ```
   git fetch origin
   git tag -a v1.0.0-rc.1 -m "SweClockers: The Game 1.0.0, release candidate 1" origin/release/1.0
   git push origin v1.0.0-rc.1
   ```

3. `.github/workflows/release.yml` runs on the tag. `tools/check_release_tag.sh` first: the name must be `vX.Y.Z` or `vX.Y.Z-rc.N`, `project.godot` must say `X.Y.Z`, and the commit must be on `origin/release/X.Y`, or nothing is built. Then it installs the pinned Godot, exports the web and Windows presets, runs `tools/check_all.sh`, packs the zips with `tools/pack_release.py` and, in a second job that is the only one with write access, publishes the release: both zips, `SHA256.txt` and `BUILD.txt`, with the list of merged PRs added by GitHub. An `-rc.N` tag is marked as a pre-release; "Latest" goes to the highest non-candidate version, so `v0.4.1` after `v1.0.0` does not take it. The dry runs on the pull request that added it took 4 min 47 s and about 9 minutes on GitHub runners, 3 min 37 s of the first in the checks.
4. If the workflow fails, fix what it names and run it again from the Actions tab; the tag stays. A release that already exists gets its files replaced. If the build itself was wrong, never move or delete the tag: bump the patch (`v1.0.1`) and tag again. The exception is a release nobody has used, which Dennis may delete together with its tag.
5. A pull request that changes the release machinery, and the Actions tab's "Run workflow", run the same build and keep the files as the run's artifact for 14 days. They publish nothing.

The checksum and file names of a build go into `docs/PLAYTEST-SV.md` after the tag, from the release's `SHA256.txt`; a rebuild of the same commit on another day is not byte-identical because the stamp holds the date.

## Numbers

`X.Y.Z`: `X.Y` is the line (`0.4`, `1.0`), `Z` counts fixes. `1.0.0` is the submitted build. The version on `main` is the number the next cut will carry, so it moves in the cut's PR; until `release/1.0` exists `main` still says `0.4.0`, and the title screen of a `:main` image shows the commit that tells builds apart.

## Settings Dennis can apply

GitHub, Settings, Rules, Rulesets. As far as I know, a private repository on a free personal plan does not enforce rulesets or branch protection (public repositories and paid plans do); if the page offers only an upgrade, these are what to turn on when that changes, and `CLAUDE.md` is the only guard until then.

| Ruleset | Targets | Rules |
|---|---|---|
| Branches | the default branch and `release/**` | Restrict deletions. Block force pushes. Require a pull request before merging, with 0 approvals (Dennis is the only merger). Restrict creations (it only matters for `release/**`), with the repository admin role on the bypass list so Dennis can cut. |
| Tags | `v*` | Restrict creations, updates and deletions, with the repository admin role on the bypass list: only Dennis can tag, and nobody can move a tag. |

Leave "Require status checks" off for now. The Docker workflow only runs for pull requests that touch the Docker files, so a required check would wait for ever on every other PR. The checks that matter (`tools/check_all.sh`) run in the release workflow and on the author's side, not on every PR; a PR check that runs them is a possible later step.

Settings, General, Pull Requests: allow merge commits (the recipe above is written for them), and turn on "Automatically delete head branches". Workflow permissions can stay read-only by default: `release.yml` asks for what it needs on its own jobs.

## When to cut

- **`release/0.4`: not cut (Dennis, 22 Oct).** `v0.4.0` (21 Oct, `b52c5a1`) stays a tag, the build the playtest kit names and the fallback in the roadmap. If a tester's bug on 0.4.0 ever needs a fix, cut the branch from the tag then ("Cutting a release branch" has the commands and the workflow files to bring in). Its fixes would mostly be "release only", because `main` has moved 155 commits since (the world, the boss battles).
- **`release/1.0`: at the release candidate, Wed 25 Nov, not at the feature freeze, Wed 18 Nov.** From the freeze until the candidate `main` takes fixes only, so a branch would double every fix for a week with nothing to protect. Cut at the candidate, tag `v1.0.0-rc.1`, and `main` is free from that moment for anything that must not be in 1.0.0. Cut earlier (at the freeze) if post-1.0 work is going to be merged before 27 Nov. The submitted build is `v1.0.0` on `release/1.0` (Fri 27 Nov), with Sat 28 to Mon 30 Nov as buffer for `v1.0.1`.
- Later lines (`release/1.1`) follow the same rule: cut when `main` needs to take work that the shipped version must not have.

## Not done yet

- **A Docker image per release.** Dennis wants releases to produce images as well and asked on 22 Oct for it not to be wired yet. The plan when it is: `docker.yml` also runs on tags and publishes `:X.Y.Z` (and `:X.Y`, which follows the newest patch of the line) from the tag, plus `:release-X.Y` from pushes to `release/**`, with the same tag guard as `release.yml`. Until then only `main` publishes (`:main`, `:sha-<commit>`).
- **A rolling build off `main`.** Not planned. `:main` serves web testers and the Actions tab builds an exe on demand.
- **Backport automation.** A label that opens the backport PR with a bot is possible; the manual recipe is short enough for now.
- **Cleanup.** `world-1.0` was merged into `main` by #190 and can be deleted.
- **Files in a private repository.** Release files can only be downloaded by people with access to the repository. The release sites (24 Oct, live once the domain is set up) mirror them publicly: `download.swecthegame.se` has every release's Windows zip and `swecthegame.se` plays the Latest one (`docs/HOSTING.md`, "The release sites").
