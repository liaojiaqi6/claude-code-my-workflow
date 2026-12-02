# Archive-backed final cleanup

The user authorized removing only the 50 verified archived originals. Cleanup completed with fresh source/archive SHA256 checks and no research pipeline execution.

- Removed: 18 obsolete experiment scripts/configs, 30 superseded RDS caches and two staged binary duplicates (23,379,873,073 logical bytes).
- Preserved: all final/raw data, 110 required/support files, approved decisions, historical releases, receipts, rollback backups, 42 frozen sources and all 18 staging metadata/fixture files.
- Git history, index and unrelated working changes remain unchanged; no commit or push was performed.

The archive is now under `D:/ResearchArchives/ASIF_CARD_GY_20261118_203930`. The original manifests still record the C: backup location. When locating a backup file, replace the prefix `C:/Users/liaoj/ResearchArchives` with `D:/ResearchArchives`. Use the recorded original path as the restoration destination. [Relocation and checksum record](D:/ResearchArchives/RELOCATION_20261119.json)

Use the literal source/archive map in `archive_manifest.json` for restoration. The two retired staging binaries must be restored to their original paths before historical binary/native validation. Current metadata stays in place. Never overwrite later files automatically.

Cleanup evidence: `quality_reports/gy_final_cleanup_20261118/retirement_verified.json`.
