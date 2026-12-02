# Übergabe #839 (2026-12-02, nach Phase 6 GREEN)

- Implementierung liegt ungesichert im Worktree (Commit blockt der Hook bis Adversary VERIFIED):
  `.github/workflows/testflight.yml`, `.github/actions/select-xcode-27/action.yml`, `scripts/imac_runner.sh` (neu),
  `docs/reference/testflight.md`, `CLAUDE.md`. Tests: `scripts/test_ci_xcode27.py` (RED-Commit ad3a2d2).
- GREEN automatisch freigegeben (AUTO_GREEN=done), Artefakt `test-run-output.txt` registriert (39 Tests OK, 59 Module 0 rot).
- Phase jetzt `phase6b_adversary`; Gerüst `adversary-dialog.md` erzeugt, Risiko hoch → 2 Runden.
- `qa_gate.py --run` geht nicht: openspec.yaml hat kein `qa_gate.test_command` → Datei-Modus
  `qa_gate.py docs/artifacts/spike-839-xcode-cloud/test-run-output.txt --checklist … --infra --no-visual "CI-Umbau ohne UI"`.
- Für Phase 7 (Runner einrichten): `imac_runner.sh install` nutzt `gh api` für Runner-Version und Token; ob `gh`
  auf dem iMac angemeldet ist, ist ungeprüft → sonst `RUNNER_TOKEN` vom MacBook mitgeben. Fork-PR-Freigabe auf
  `all_external_contributors` setzen (DoD). Belege A–C aus dem echten TestFlight-Lauf nach dem Merge.
