# Build DARK STREET on GitHub Actions

This archive contains the Godot project at its root and a matching copy in `ds_work/`. If you upload the whole archive's extracted contents to the repository root, GitHub Actions will detect `.github/workflows/android.yml` automatically. Alternatively, upload the contents of `ds_work/` as the repository root; that folder also contains the workflow.

1. Push the project to the `main` or `master` branch.
2. Open **Actions** in the GitHub repository and enable workflows if prompted.
3. Push a commit, or select **Build DARK STREET Android APK** → **Run workflow**.
4. When the run succeeds, open the run and download the `DARK-STREET-Android-APK` artifact.

The workflow uses Godot 4.3 stable, Java 17, Android SDK platform 34 and exports a debug APK. It does not create a signed Play Store release. The APK is produced only if project import and Godot Android export both succeed; inspect the Actions log if the run fails.

Godot's Android export preset is used as the authoritative build path because the engine runtime and project resources must be packaged together. The standalone `android/` Gradle project is not used to build the game APK.
