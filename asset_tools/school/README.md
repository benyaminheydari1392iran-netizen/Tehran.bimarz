# School textbooks catalogue

`textbooks_1405.json` lists the official 1405-1406 textbooks per grade (1-9) and per track for grades
10-12 (riazi / tajrobi / ensani), with each book's page on chap.sch.ir (the Ministry of Education's
free textbook site, run by OERP). Source: the 1405-1406 list on porabzar.ir/textbooks, which links
every title to chap.sch.ir. Common grade 10-12 books missing from that list link to their grade's
category page on chap.sch.ir. `game/scripts/textbooks.gd` is generated from it.

The PDFs themselves are not bundled (all grades together are well over 1 GB); the game opens the
official page in the phone's browser.
