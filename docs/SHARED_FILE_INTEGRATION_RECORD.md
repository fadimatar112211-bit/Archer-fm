# Shared-file integration record

Date: 2026-11-29

Destination: fadimatar112211-bit/Archer-fm
Working branch: integration/additive-unified-merge
Source: fad-sl/Archer-fm @ integration/unified-main

The 27 shared-content files listed in the integration workflow were
updated from the source branch because those versions contain the
expanded runtime, economy, controls, account, hero, monster, asset,
and test integrations. The destination .gitignore was merged by
union so destination-only ignore rules remain present.

pubspec.yaml now includes the source dependencies and runtime asset
declarations. main.dart now starts the account-aware home flow.
Arena and combat files now include the expanded source runtime:
economy, mines/resources, hero progression, weapon handling, combo,
ultimate attacks, monster navigation and projectiles.

This is a source-based integration pass, not a claim that every
behavior is already validated. Follow-up CI must pass before this
branch is merged into main. Any analyzer/test failures must be
fixed on this branch and recorded.
