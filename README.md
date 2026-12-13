# Universal-Downloader — v1.0.0 Release Instructions

## 1. Project Information

- **Project:** Universal-Downloader
- **Repository:** https://github.com/MrhRafi3/Universal-Downloader.git
- **GitHub Owner:** MrhRafi3
- **Target Version:** 1.0.0
- **Android Build Number:** 1
- **Release Tag:** v1.0.0
- **GitHub Release Title:** Universal-Downloader v1.0.0
- **Target Platform:** Android
- **Release Artifact:** Production-signed APK

## 2. Main Objective

Prepare, build, verify, and publish the Universal-Downloader Android application as its first public GitHub release.

The workflow must:

1. Inspect the current repository state.
2. Verify that the latest intended code is pushed to GitHub.
3. Prepare release metadata.
4. Run required quality checks.
5. Build production APK files.
6. Verify the generated APK artifacts.
7. Create a GitHub release.
8. Upload the verified APK files.
9. Provide a final release report.

Execute the workflow sequentially and efficiently.

Do not repeat audits or perform unnecessary planning loops.

## 3. Critical Project Rules

- Preserve the existing application architecture.
- Do not redesign or unnecessarily modify the UI.
- Do not rewrite existing working functionality.
- Do not modify unrelated backend code.
- Do not remove existing dependencies without a genuine reason.
- Do not introduce unnecessary dependencies.
- Do not modify Instagram implementation.
- Do not break YouTube or Facebook downloading.
- Preserve existing user changes.
- Never overwrite existing work without inspecting it.
- Never expose credentials, tokens, signing passwords, or private keys.
- Never commit `.env`, keystore files, passwords, or secrets.
- Do not publish a debug APK as a production release.
- Do not force-push Git history.

## 4. Platform Availability Requirements

The following platform status must remain unchanged:

| Platform | Release Status |
|---|---|
| YouTube | Supported |
| Facebook | Supported |
| Direct Media URLs | Supported where compatible |
| Instagram | In Progress |

Instagram requirements:

- Keep Instagram visibly marked as In Progress.
- Keep Instagram download actions disabled.
- Preserve existing Instagram backend engines and implementation.
- Keep the existing user-facing development notice.
- Do not claim Instagram downloading works.
- Do not spend time attempting to fix Instagram during this release.

YouTube and Facebook functionality must remain unaffected.

## 5. Repository Inspection

Start from:

`~/Documents/PROJECTS/Universal-Downloader`

Run a minimal release-focused inspection.

Check:

- Current Git branch.
- Working tree status.
- Latest commit.
- Git remote URL.
- Whether the latest intended commit exists on GitHub.
- Existing Git tags.
- Existing GitHub releases.
- `.gitignore` coverage.
- Current `pubspec.yaml`.
- Existing release documentation.

Expected remote:

`https://github.com/MrhRafi3/Universal-Downloader.git`

Do not discard uncommitted changes.

If unexpected changes or conflicts are found, inspect them before proceeding.

If the latest intended changes are not pushed, stop and report the exact Git issue rather than silently overwriting or force-pushing anything.

## 6. Release Metadata

Inspect `pubspec.yaml`.

Set the application version to:

`version: 1.0.0+1`

Preserve all other existing metadata and dependencies.

Ensure that the repository contains appropriate release documentation.

If `CHANGELOG.md` does not exist, create it with verified version 1.0.0 features and limitations.

Do not add unverified feature claims.

## 7. GitHub Authentication

Check GitHub CLI authentication:

`gh auth status`

Verify that the authenticated account has permission to publish releases in:

`MrhRafi3/Universal-Downloader`

If authentication is unavailable, stop and request user action.

Never request or print a personal access token in the terminal output.

## 8. Android Release Signing

Inspect the existing Android signing configuration.

Determine whether a valid production signing setup already exists.

Check:

- Gradle release build configuration.
- Existing signing configuration.
- Keystore references.
- Required environment variables.
- Release build type.

### Security Requirements

- Never generate a fake production signature.
- Never commit a keystore.
- Never commit signing passwords.
- Never expose signing credentials.
- Never use debug signing for the public production release.
- Never replace an existing keystore.
- Never change signing configuration without understanding its existing setup.

If production signing is not configured or credentials are unavailable:

**STOP HERE.**

Report exactly what is missing and ask the user to configure production signing.

Do not upload a debug APK as a substitute.

## 9. Quality Checks

Run commands from the project root.

### Dependencies

`flutter pub get`

### Static Analysis

`flutter analyze`

### Tests

`flutter test`

Review failures carefully.

Do not hide or ignore failing tests.

Fix only genuine release-blocking issues related to this release.

Avoid unrelated refactoring.

If a pre-existing issue prevents a clean result, document it and ask before proceeding if it affects release safety or functionality.

### Release Gate

Before building, verify:

- YouTube functionality has not been unintentionally changed.
- Facebook functionality has not been unintentionally changed.
- Instagram remains In Progress.
- No secrets are staged.
- Release signing is valid.
- Required checks have passed.

## 10. Build Production APKs

Build release APKs using:

`flutter build apk --release --split-per-abi`

Expected output directory:

`build/app/outputs/flutter-apk/`

Expected ABI artifacts, when generated:

- `app-armeabi-v7a-release.apk`
- `app-arm64-v8a-release.apk`
- `app-x86_64-release.apk`

Use the actual files produced by the build.

Do not rename files unnecessarily.

Do not claim an ABI was built if its APK does not exist.

## 11. APK Verification

Verify every APK before publishing.

Check:

- File exists.
- File size is reasonable.
- APK is a release artifact.
- Package identifier is correct.
- Version name is 1.0.0.
- Version code is 1.
- APK signature is valid.
- ABI matches the artifact filename.

Use Android SDK tools such as `apksigner` and `aapt` or equivalent available tools.

Calculate SHA-256 checksums for every APK.

Save checksum information in a release checksum file, for example:

`SHA256SUMS.txt`

Only verified production-signed APKs can be uploaded.

If verification fails, stop and report the exact problem.

## 12. Git Release Metadata

Before committing, inspect:

`git status --short`

Ensure no secrets, keystores, generated build directories, or unrelated files are staged.

If release metadata needs a new commit:

- Stage only the required release documentation and version metadata.
- Use commit message:

`chore(release): prepare v1.0.0`

Push the intended branch normally.

Do not force-push.

If no metadata changes are needed, do not create an unnecessary commit.

## 13. Git Tag

Check whether `v1.0.0` already exists locally or remotely.

If the tag does not exist, create an annotated tag:

`git tag -a v1.0.0 -m "Universal-Downloader v1.0.0"`

Push it:

`git push origin v1.0.0`

Never overwrite an existing tag.

If an existing tag points to a different commit, stop and report the conflict.

## 14. GitHub Release Publication

Use GitHub CLI.

Before creating the release, verify:

- Correct repository.
- Correct release tag.
- Correct target commit.
- APK verification completed.
- Checksum file exists.
- No existing release will be overwritten.

Create a GitHub Release with:

**Title:**

`Universal-Downloader v1.0.0`

**Tag:**

`v1.0.0`

**Release notes:**

Include:

- Initial public release.
- Supported YouTube downloading.
- Supported Facebook downloading.
- Direct media URL support where compatible.
- Download management.
- Download history and media library.
- Updated application UI.
- Light and dark themes.
- Instagram explicitly marked as In Progress.
- Known limitations.

Upload:

- All verified production APKs.
- `SHA256SUMS.txt`

Publish the release publicly.

Do not upload debug APKs, keystores, passwords, or unrelated build files.

If GitHub release creation fails, do not claim publication succeeded.

## 15. Final Verification

After publication, verify the GitHub release exists.

Confirm:

- Release tag is `v1.0.0`.
- Release title is correct.
- Release is published, not a draft.
- APK assets are attached.
- APK asset downloads are available.
- Checksum file is attached.
- Release notes accurately describe platform availability.

Expected release URL:

https://github.com/MrhRafi3/Universal-Downloader/releases/tag/v1.0.0

## 16. Final Report

Provide a concise report containing:

### Repository
- Repository URL.
- Branch name.
- Final commit hash.
- Tag status.

### Application
- Version name.
- Version code.
- Package identifier.

### Quality
- `flutter analyze` result.
- `flutter test` result.
- Any remaining warnings or limitations.

### APK Artifacts

For each generated APK, report:

- Filename.
- ABI.
- File size.
- Signature verification result.
- SHA-256 checksum.

### GitHub Release
- Release title.
- Tag.
- Publication status.
- Public release URL.
- Uploaded asset names.

### Blockers

Clearly report any unfinished steps.

Never report success for an operation that was not actually verified.

---

# 17. Execution Strategy

Follow this exact order:

1. Inspect repository and Git state.
2. Verify GitHub authentication and remote.
3. Prepare version and release documentation.
4. Verify Android production signing.
5. Run Flutter quality checks.
6. Build production APKs.
7. Verify APK signatures, metadata, and checksums.
8. Commit and push release metadata if needed.
9. Create and push the `v1.0.0` tag.
10. Publish the GitHub Release.
11. Verify the published release and assets.
12. Provide the final report.

Keep the workflow linear.

Do not repeatedly audit completed stages.

Do not use unnecessary subagents.

Do not stop for approval between safe, reversible steps.

Stop and request user action only for:

- Missing production signing credentials.
- Git conflicts or unexpected destructive changes.
- Missing GitHub permissions.
- Failed release-critical tests.
- Invalid APK signatures.
- Existing conflicting release tags.
- Any irreversible or security-sensitive operation that requires user authorization.

**Final Objective:** Publish a verified, production-signed Universal-Downloader Android v1.0.0 release on the official GitHub repository.
