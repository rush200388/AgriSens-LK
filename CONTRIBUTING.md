# Seven-member collaboration

Keep one private GitHub repository. The integrated code predates this division; import it in an honestly labelled baseline commit. Do not create old or fictional contributions. Each member takes ownership of a module, makes real improvements, runs a relevant test, and documents the observed outcome. Only commit work you completed, under your own account.

## Owner

Review the exported source and reference ZIPs for credentials, personal details and unexpected data. Create a private GitHub repository named AgriSense-LK without initializing it. Invite the other 6 members via Settings > Collaborators. Use a clean Git repo in the exported AgriSense-LK folder (not the original live project):

```powershell
git init -b main
git add .
git diff --cached --stat
git status
git commit -m "Import existing integrated AgriSense LK prototype"
git remote add origin https://github.com/YOUR_USERNAME/AgriSense-LK.git
git push -u origin main
```

Replace YOUR_USERNAME. Before committing, review staged files and contents (especially configs) for secrets and personal data. The exporter uses an allowlist and basic checks, not a complete security audit. Do not commit the external member-packs folder. If the repo already exists, clone it and coordinate rather than force-pushing or replacing the history.

## Every member

Accept the invitation, clone the full repo, and work in your assigned branch. Set your own Git author name and email associated with your GitHub account (your GitHub-provided noreply email is fine). Examples:

```powershell
git clone https://github.com/YOUR_USERNAME/AgriSense-LK.git
cd AgriSense-LK
git config user.name "YOUR OWN NAME"
git config user.email "YOUR OWN GITHUB COMMIT EMAIL"
git switch -c feature/YOUR-ASSIGNED-BRANCH
```

Edit the assigned module, test changes, then stage specific changed files using git add <file>, review git diff --cached, commit with a descriptive message, and push:

```powershell
git commit -m "Describe the actual completed change"
git push -u origin HEAD
```

Open a pull request targeting main, describe changes and actual verification, ask another member to review, and fix issues before merge. If a normal merge commit is available, use it to retain each commit. Do not force-push shared branches or commit other people's changes as your own. For changes in main.dart, coordinate UI, farm and weather modifications; merge one PR at a time and pull latest main before editing overlapping sections.

## Branch owners

1. feature/mobile-ui
2. feature/ai-model
3. feature/api-integration
4. feature/auth-officer
5. feature/farm-database
6. feature/weather-guidance
7. feature/testing-docs

## Assessment evidence

Each member records their PR link, actual commit hashes, test steps and outcome, and a brief explanation of their module. Use commit history and PR reviews rather than commit-count targets. Marks or PASS results must be based on work that was actually performed. Update the report's cover with correct team information only after members confirm it.
