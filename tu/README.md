# tu/: the decompilation, one file per retail object

`tu/<library>/<object>.cpp`, names from the March 2007 dev maps (the play/profile/test maps for code the LTCG release
map lists as "CIL module"), each object's functions in retail order with one flag set (`// @flags`). This is the layout
the final build compiles. Accepted units are listed in metadata/matching/units.tsv; the agent lanes write candidates
and only the judge accepts them (tools/unit-accept.sh -> tools/judge.sh). Rules: docs/PLAN-clean-decomp.md, "How a
unit is made". Files change here only through an acceptance.
