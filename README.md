# LevelUp Teacher Toolkit — GitHub Actions Android APK Builder

Everything you need to automatically build an installable Android `.apk` for **LevelUp Teacher Toolkit** using **GitHub Actions** (no Android Studio required on your computer).

## What's Inside
- `www/index.html` — The complete, mobile-optimized, child-friendly LevelUp Teacher Toolkit web app (Admin, Teacher, and Student portals, Class 1–5 NCERT Question Bank, editable Notes-to-Q&A Studio, targeted assignments with retry policies, evidence-only mastery, attendance CSV, and backup/restore).
- `package.json` & `capacitor.config.json` — Pre-configured Capacitor 6 wrapper (`edu.levelup.teachertoolkit`).
- `.github/workflows/build-apk.yml` — Automated GitHub Actions workflow that installs Capacitor, generates the Android project, compiles the APK with Java 17 & Gradle, and publishes `LevelUp-Teacher-Toolkit.apk` as a downloadable artifact.

## How to Build Your APK on GitHub (4 Steps)

1. **Create a new repository on GitHub** (public or private), e.g., `levelup-teacher-toolkit-apk`.
2. **Upload all files from this ZIP** into the root of your repository (make sure the `.github/workflows/build-apk.yml` file is included — if uploading via the GitHub web UI, ensure hidden `.github` folders are uploaded, or push via Git):
   ```bash
   git init
   git add .
   git commit -m "Initial LevelUp Android APK setup"
   git branch -M main
   git remote add origin https://github.com/<your-username>/<your-repo>.git
   git push -u origin main
   ```
3. **Open the Actions tab** in your GitHub repository. The **Build LevelUp Android APK** workflow will start automatically (you can also click **Run workflow** manually anytime).
4. **Download & install your APK**: Once the run turns green (~2–3 minutes), click the completed run, scroll down to **Artifacts**, and download **`LevelUp-Teacher-Toolkit-APK`**. Unzip it to get `LevelUp-Teacher-Toolkit.apk` and install it on your Android phone.

## Local Build Option (Optional)
If you have Node.js 20, Java 17, and Android SDK installed locally:
```bash
npm install
npx cap add android
npx cap sync android
cd android && ./gradlew assembleDebug
```
The APK will be generated at `android/app/build/outputs/apk/debug/app-debug.apk`.
