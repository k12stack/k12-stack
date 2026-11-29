# Source library

`source-library.json` lists every source the engine relies on, its tier (1 binding law, 2 official guidance, 3 professional guidance, 4 secondary or internal), its authority type, the revision shown, when it was last checked, **exactly which sections were read**, and its status. `not_yet_read` lists sources that matter but haven't been read; nothing can be VERIFIED on their strength.

Primary sources come first. The companion [records knowledge base SOURCES.md](../../texas-records-management/SOURCES.md) holds the records statutes and schedules in more detail. This library adds FERPA (34 CFR §§99.3, 99.4, part of 99.32), IDEA (34 CFR §300.624), Texas Education Code Ch. 26 (§§26.002, 26.004, 26.008), Texas Family Code Ch. 153 (§§153.012, 153.073, 153.074, 153.132) and NIST SP 800-88 Rev. 2, all read on 2026-11-29.

To add a source: read it at the official site, add an entry with `read` listing the sections, then cite its id from rules in `../data/build_registries.py`. `../reference-model/validate.py` rejects rules that cite unknown sources, or that are VERIFIED on an unverified source.
