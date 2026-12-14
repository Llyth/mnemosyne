# Publishing a release

Reach for this when asked to publish or cut a release. The **Release** workflow builds, uploads and publishes; [CONTRIBUTING.md](../../CONTRIBUTING.md#releases) says what each of its steps does.

1. **Read the draft.** `gh release list --limit 3` shows the draft and its version, `gh release view v<version> --json body -q .body` its notes. Done when every addon pull request merged since the last release sits under its right section. A wrong one gets its label fixed on the pull request, then `gh workflow run release.yml --ref main -f publish=false` redrafts the notes.
2. **Publish.** `gh workflow run release.yml --ref main -f publish=true`, then `gh run watch <run id> --exit-status`. Done when the run is green. A red run leaves the draft unpublished: diagnose it with `gh run view <run id> --log-failed` before running it again.
3. **Check the release.** `gh release view v<version> --json isDraft,assets` shows it published, with `Mnemosyne-v<version>-forever.zip` and `release.json` attached, and `gh release list` marks it Latest. CurseForge holds new files for moderation (8:00 to 15:00 CET), so its page can lag behind.
4. **Name it in README.md.** Open a `docs:` pull request that sets the status line to the new version and adds what the release brought, in players' words, taken from the draft's Features section, and drops the "Not released yet" note. Done when that pull request is open and its CI is green ([review-pr.md](review-pr.md)).

The release is done when it is Latest with both files attached and README.md's status line names it.
