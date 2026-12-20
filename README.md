# aiaa-research

Research papers by Propulsive Landers at Georgia Tech, one folder per paper or project. Each folder was imported from its
old repository with its full git history.

| Folder | What it is | Status |
|---|---|---|
| [`lossless-navigation/`](lossless-navigation) | Powered-descent guidance research: why lossless convexification cannot be exact for 5-DOF and 6-DOF descent, and our faster planner. Formerly the `lossless-navigation-paper` repo. | See below |
| [`collaborative-navigation/`](collaborative-navigation) | Collaborative navigation paper: ROS 2 drone simulation and application code. Formerly `Collaborative-Navigation-Paper`. | In progress |

Inside `lossless-navigation/`:

| Folder | What it is | Status |
|---|---|---|
| [`aiaa-2027-impossibility/`](lossless-navigation/aiaa-2027-impossibility) | AIAA Regional Student Conference paper 1: *Lossless Convexification Is Impossible for Attitude-Rate-Limited Powered Descent*. No convex program of the LCvx kind can be exact for 5-DOF or 6-DOF descent once the thrust direction is tied to a body that turns at a finite rate. Proved and machine-checked in Lean. | Draft, 10 of 11 pages |
| [`aiaa-2027-algorithm/`](lossless-navigation/aiaa-2027-algorithm) | AIAA Regional Student Conference paper 2: *A Sound Single Convex Program for Powered-Descent Guidance of a Gimbaled Lander*. Our planner (CoP-SOCP): one SOCP whose plans are all flyable, about 30 times faster than successive convexification, giving up completeness. | Draft, 11 of 11 pages |
| [`paper/`](lossless-navigation/paper) | The comprehensive 49-page paper behind both. | Reference |
| `lean/`, `numerics/`, `solver/`, `math/` | Lean proofs, certificates and numerics, the planner and benchmarks, written-out proofs. | Research workspace |

## The two AIAA student-conference papers

Target: the AIAA Region II Student Conference (Georgia Tech's region), 5 to 6 April 2027 at Mississippi State University.
Abstracts are due in January 2027 and final papers in February 2027; check the Region II call for papers for exact dates.

The two papers are standalone: neither cites the other or the comprehensive paper. Each cites only this repository, for
the Lean sources, certificates and software. They do not contradict each other: the first proves that no convex program
is *exact* (feasible at exactly the landings that exist); the second gives a program that is *sound but not exact*
(everything it returns is flyable, and it refuses some landings that exist). Do not describe the second as
"convexifying" the problem.

### Build

From each paper's folder (`lossless-navigation/aiaa-2027-*`):

```bash
latexmk -pdf main.tex
```

Figures are regenerated with `../solver/.venv/bin/python make_figures.py` from the same folder (needs the solver environment in
`lossless-navigation/solver`, see its README). The algorithm paper's Fig. 3 and every number in it come from
`lossless-navigation/solver/RESULTS-FLAT.md`; the impossibility paper's Fig. 2 reads `solver/results/audit_hop_ring.json`.

### Format: the rules they follow

From the AIAA Regional Student Conference Rules (version dated June 2026, the latest published) and AIAA's manuscript
instructions:

| Rule | Status |
|---|---|
| At most 11 pages, single column, 8.5 x 11 in, **including** acknowledgments, references and appendices | 10 and 11 pages |
| AIAA Meeting Paper format ("Use the Word Template"); deviations may disqualify | Built with AIAA's official LaTeX class `new-aiaa.cls` (v1.2, `conf` option), the one AIAA links from its Technical Presenter Resources. AIAA states the LaTeX and Word templates give the same format. If the region insists on the Word file, the content has to be moved into it. |
| Every author identified in the first-page footnote by status, role (Contributing Student Author or Mentor Author) and AIAA membership. Example from the rules: "Undergraduate Student, Department of Aerospace Engineering, AIAA University Student and Contributing Student Author" | Placeholders in brackets |
| Undergraduate and Graduate categories: at most two Contributing Student Authors. Team category: three or more, at least half undergraduates. Up to two Mentor Authors, listed after the students | Two student placeholders and one mentor in each paper |
| A student may be a Contributing Student Author on **one** paper only in the High School, Undergraduate and Graduate categories (more than one in the Team category). Individuals or teams presenting more than one paper can win at most one award | Two papers need two different sets of students, or enter both in the Team category |
| Contributing Student Authors must be AIAA University or High School Student Members | For you to confirm |
| Not presented at another conference and not accepted for publication | For you to confirm |
| Must follow the AIAA policy on the use of artificial intelligence | See below |
| Abstract for the call: 1 to 2 paragraphs, at most 1000 words | The papers' abstracts can be used |
| Do not add a paper number or copyright statement; AIAA adds them. A copyright form is needed only if you opt in to publication | None added |

Sources: [Regional Student Conference rules (PDF)](https://aiaa.org/wp-content/uploads/2025/03/regional-student-conference-rules_June-2026Final_.pdf),
[2026 student conferences webinar (PDF)](https://aiaa.org/wp-content/uploads/2026/10/2026-AIAA-Student-Conferences-Webinar.pdf),
[AIAA Regional Student Conferences](https://aiaa.org/get-involved/university-students/regional-student-conferences/),
[AIAA LaTeX template for conferences](https://www.overleaf.com/latex/templates/latex-template-for-the-preparation-of-papers-for-aiaa-technical-conferences/rsssbwthkptn),
[AIAA ethical standards, Section 3 on AI](https://aiaa.org/publications/publish-with-aiaa/ethical-standards-for-publication-of-aiaa-technical-papers/).

### Before you submit

1. **Eligibility of AI-produced work. Ask your faculty advisor and the Region II judging chair first.** The rules say "the
   primary concept of a paper must be the work of the Contributing Student Author(s)" and that a substantive portion of the
   work must be theirs. AIAA's AI policy says AI in writing should mainly improve readability, and that AI used in the
   research must be described and disclosed. Here an AI system derived the proofs, wrote the software, ran the experiments and
   drafted both texts. Each paper's Acknowledgments says so; do not soften it.
2. **Rewrite the text in your own words.** Use the drafts for structure, equations, numbers and figures.
3. **Check everything you sign.** For the algorithm paper: work through the proof (Sec. VI; long form in
   `lossless-navigation/math/10-landing-proof.md`), run `lossless-navigation/solver/tests`, and rerun
   `solver/scripts/example_landing.py` and `replay_flat.py`. For the impossibility paper: work through Secs. IV and V, build
   the Lean project (`lossless-navigation/lean/LcvxObstruction`, commands in `lossless-navigation/AUDIT-2026-11.md`) and run
   `lossless-navigation/numerics/independent-check/c2_bstar_delta80.py`.
4. **Name the independent reviewer only with permission.** The impossibility paper's Acknowledgments has a placeholder for the
   person who found the missing condition in Theorem 2.
5. **Fill in the brackets:** author names, statuses, department, AIAA membership, mentor, and the sentence in each
   Acknowledgments that says what the students did.
