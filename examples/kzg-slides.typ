// KZG Polynomial Commitment Scheme — Seminar Slides
// 15 minutes, crypto grad students (familiar with EC + pairings, new to KZG)

#import "@preview/touying:0.7.0": *
#import themes.university: *
#import "@preview/cetz:0.4.2"
#import "@preview/fletcher:0.5.8" as fletcher: node, edge
#import "@preview/theorion:0.5.0": *
#import cosmos.clouds: *
#show: show-theorion

#let cetz-canvas = touying-reducer.with(reduce: cetz.canvas, cover: cetz.draw.hide.with(bounds: true))
#let fletcher-diagram = touying-reducer.with(reduce: fletcher.diagram, cover: fletcher.hide)

// Semantic colors
#let positive = rgb("#0173B2")
#let negative = rgb("#DE8F05")
#let emphasis = rgb("#029E73")
#let neutral = luma(140)
#let accent = rgb("#CC78BC")

#let pos(body) = text(fill: positive, body)
#let con(body) = text(fill: negative, body)
#let HL(body) = text(fill: emphasis, body)

#show: university-theme.with(
  aspect-ratio: "16-9",
  config-common(
    handout: true,
    frozen-counters: (theorem-counter,),
  ),
  config-info(
    title: [KZG Polynomial Commitment Scheme],
    subtitle: [Setup · Commit · Open · Verify · Batch Opening],
    author: [Presenter: \[name\]],
    date: datetime.today(),
    institution: [Shanghai Jiao Tong University],
    logo: emoji.school,
  ),
)

#title-slide()

// ============================================================
= Overview
// ============================================================

== Outline

+ Why polynomial commitments?
+ Trusted setup & structured reference string
+ KZG construction: Commit, Open, Verify
+ Correctness & intuition
+ Batch opening optimization
+ Summary & open questions

// ============================================================
= Motivation
// ============================================================

== The Verification Bottleneck

_Problem_: A prover holds a polynomial $f(X)$ of degree $d$. A verifier wants to check $f(z) = v$ — without receiving all $d+1$ coefficients.

#pause

*Naive approach*: send $f$ in full → #con[$O(d)$ communication]

#pause

*Desired properties*:
- *Binding*: prover cannot equivocate about $f$
- *Hiding* (optional): commitment reveals nothing about $f$
- *Succinct*: commitment and proof are $O(1)$ group elements

#pause

#HL[KZG (2010)]: achieves all three, with $O(1)$ verification via a single pairing check

== Where KZG Appears in Practice

#table(
  columns: (1.5fr, 2fr),
  align: (left, left),
  stroke: none,
  table.header[*System*][*Role of KZG*],
  table.hline(),
  [Plonk / Marlin / Groth16], [Polynomial evaluation proof in SNARK backend],
  [Ethereum EIP-4844], [Blob commitment for data availability],
  [Verkle trees], [Replace Merkle hashes with KZG commitments],
  [STARK → SNARK wrapping], [Compress FRI-based proofs via KZG],
)

#pause

_Common thread_: reduce a complex statement to a *polynomial identity*, then prove it with KZG

// ============================================================
= Background
// ============================================================

== Pairing Recap (What We Need)

Let $bb(G)_1, bb(G)_2, bb(G)_T$ be cyclic groups of prime order $p$, with generators $g_1, g_2$.

A *bilinear pairing* $e: bb(G)_1 times bb(G)_2 -> bb(G)_T$ satisfies:

$ e(a dot g_1, b dot g_2) = e(g_1, g_2)^(a b) quad forall a, b in bb(F)_p $

#pause

*Key property for KZG*: given $[alpha]_1 = alpha dot g_1$ and $[beta]_2 = beta dot g_2$, we can compute $e(g_1, g_2)^(alpha beta)$ _without knowing_ $alpha$ or $beta$.

#pause

*Notation shorthand*: $[x]_1 := x dot g_1$, #h(1em) $[x]_2 := x dot g_2$

// ============================================================
= KZG Construction
// ============================================================

== Protocol Overview

#fletcher-diagram(
  node-stroke: 0.5pt + positive,
  node-corner-radius: 4pt,
  spacing: (18mm, 12mm),
  node-fill: positive.lighten(92%),
  node((0, 0), align(center)[$sans("Setup")$ \ trusted]),
  node((1, 0), align(center)[$sans("Commit")$ \ prover]),
  node((2, 0), align(center)[$sans("Open")$ \ prover]),
  node((3, 0), align(center)[$sans("Verify")$ \ verifier]),
  edge((0, 0), (1, 0), "->", label: [SRS]),
  edge((1, 0), (2, 0), "->", label: [$C$]),
  edge((2, 0), (3, 0), "->", label: [$C, z, v, pi$]),
)

#v(0.5em)

- *Trusted party* runs $sans("Setup")$ once → publishes *structured reference string* (SRS)
- *Prover*: commits to $f$, later opens at any point $z$
- *Verifier*: checks the opening with one pairing equation

== Step 1: Trusted Setup

_Input_: maximum degree bound $d$, secret $tau in bb(F)_p$

$ sans("SRS") = (
  [1]_1, [tau]_1, [tau^2]_1, dots, [tau^d]_1, quad
  [1]_2, [tau]_2
) $

#pause

After generating SRS, $tau$ is *destroyed* (toxic waste).

#pause

*Security assumption*: no party learns $tau$

- In practice: multi-party ceremony — if _any one_ participant is honest, $tau$ is unknown
- Ethereum's KZG ceremony: 141,416 contributors (2023)

#pause

#con[Limitation]: SRS is *degree-bounded* — cannot commit to polynomials of degree $> d$

== Step 2: Commit

_Input_: polynomial $f(X) = sum_(i=0)^d a_i X^i$, SRS

$ C = [f(tau)]_1 = sum_(i=0)^d a_i dot [tau^i]_1 $

#pause

- Prover computes $C$ as a *multi-scalar multiplication* (MSM) in $bb(G)_1$
- Does not need to know $tau$ — only the SRS elements $[tau^i]_1$

#pause

*Commitment properties*:
- $C in bb(G)_1$ → #pos[single group element, $O(1)$ size]
- *Binding* under $d$-SDH assumption
- *Computationally hiding* (can add blinding: $C' = C + r dot [tau^(d+1)]_1$)

== Step 3: Open at a Point

_Claim_: $f(z) = v$ for public $z, v$

_Key identity_ #HL[(polynomial remainder theorem)]:

$ f(X) - v = (X - z) dot q(X) quad "where" q(X) = frac(f(X) - v, X - z) $

$q(X)$ is a polynomial of degree $d - 1$ (exact division — no remainder).

#pause

*Proof*: $pi = [q(tau)]_1 = sum_(i=0)^(d-1) b_i dot [tau^i]_1$

where $q(X) = sum_(i=0)^(d-1) b_i X^i$ is computed by polynomial long division.

#pause

The prover sends $(z, v, pi)$ to the verifier.

== Step 4: Verify

_Input_: commitment $C$, evaluation point $z$, value $v$, proof $pi$

*Pairing check*:

$ e(C - [v]_1, quad g_2) eq.quest e(pi, quad [tau]_2 - [z]_2) $

#pause

_Why this works_ — unpack the pairing:

$ "LHS" &= e([f(tau) - v]_1, g_2) = e(g_1, g_2)^(f(tau) - v) \
  "RHS" &= e([q(tau)]_1, [tau - z]_2) = e(g_1, g_2)^(q(tau)(tau - z)) $

#pause

Equality holds iff $f(tau) - v = q(tau)(tau - z)$, i.e., $f(X) - v = (X - z) q(X)$ evaluated at $tau$.

#pause

*Verification cost*: #pos[2 pairings + 1 $bb(G)_1$ scalar mul] → $O(1)$

== Worked Example

Let $f(X) = X^2 + 3X + 2$ over $bb(F)_7$, evaluate at $z = 1$.

#pause

+ $f(1) = 1 + 3 + 2 = 6 = v$
+ Quotient: $q(X) = (f(X) - 6) / (X - 1) = (X^2 + 3X - 4) / (X - 1) = X + 4$
+ Commitment: $C = [f(tau)]_1 = [tau^2 + 3 tau + 2]_1$
+ Proof: $pi = [q(tau)]_1 = [tau + 4]_1$

#pause

Verifier checks:

$ e([tau^2 + 3 tau + 2 - 6]_1, g_2) = e([tau + 4]_1, [tau - 1]_2) $
$ e([tau^2 + 3 tau - 4]_1, g_2) = e([tau + 4]_1, [tau - 1]_2) #h(1em) checkmark $

Both sides equal $e(g_1, g_2)^((tau + 4)(tau - 1))$.

== Complexity Summary

#table(
  columns: (1.5fr, 1fr, 1fr),
  align: (left, center, center),
  stroke: none,
  table.header[*Operation*][*Prover*][*Verifier*],
  table.hline(),
  [$sans("Commit")$], [$O(d)$ MSM in $bb(G)_1$], [—],
  [$sans("Open")$], [$O(d)$ poly division + MSM], [—],
  [$sans("Verify")$], [—], [#pos[2 pairings ($O(1)$)]],
  table.hline(),
  [*Proof size*], [#pos[$1$ element in $bb(G)_1$]], [],
  [*SRS size*], [#con[$O(d)$ elements]], [],
)

#pause

*Compared to Merkle-based*: KZG proof is $O(1)$ vs. $O(log n)$, but requires trusted setup

// ============================================================
= Batch Opening
// ============================================================

== Batch Opening: Motivation

_Scenario_: verifier needs $f(z_1), f(z_2), dots, f(z_t)$ for the same polynomial $f$.

#pause

*Naive*: $t$ separate proofs → $t$ pairing checks → #con[$O(t)$ verification]

#pause

*Goal*: a single proof $pi$ for all $t$ evaluations → #pos[$O(1)$ proof size, $O(t)$ verification]

#pause

_Key idea_: the polynomial $f(X) - r(X)$ vanishes at all $z_1, dots, z_t$, where $r(X)$ is the unique interpolant through $(z_i, f(z_i))$.

== Batch Opening: Construction

_Given_: evaluations $(z_1, v_1), dots, (z_t, v_t)$ with $f(z_i) = v_i$

#pause

+ *Vanishing polynomial*: $Z(X) = product_(i=1)^t (X - z_i)$
+ *Interpolation polynomial*: $r(X)$ with $r(z_i) = v_i$ for all $i$ #h(1em) #text(size: 0.85em, fill: neutral)[(Lagrange)]
+ *Quotient*: $q(X) = (f(X) - r(X)) / Z(X)$
+ *Proof*: $pi = [q(tau)]_1$

#pause

*Verification*:

$ e(C - [r(tau)]_1, quad g_2) eq.quest e(pi, quad [Z(tau)]_2) $

#pause

Verifier computes $[r(tau)]_1$ and $[Z(tau)]_2$ from the SRS — costs $O(t)$ group ops.

*Net savings*: #pos[proof is still 1 element]; verification drops from $O(t)$ pairings to #pos[2 pairings + $O(t)$ scalar muls].

// ============================================================
= Summary
// ============================================================

== Key Takeaways

+ *KZG* = polynomial commitment with $O(1)$ proof size and $O(1)$ verification (2 pairings)

+ *Core trick*: polynomial remainder theorem → quotient encodes correctness of evaluation

+ *Trusted setup* is the main trade-off — mitigated by multi-party ceremonies

+ *Batch opening* amortizes multiple evaluations into a single proof via interpolation

#pause

#v(0.5em)
*Open questions for discussion*:
- Can we remove the trusted setup? → #text(fill: neutral)[transparent alternatives: FRI, IPA, Hyrax]
- Updatable SRS? → #text(fill: neutral)[Plonk-style universal setup]
- KZG over non-pairing-friendly curves?

== References

#text(size: 0.85em)[
+ A. Kate, G. M. Zaverucha, I. Goldberg. _Constant-Size Commitments to Polynomials and Their Applications._ ASIACRYPT 2010.

+ D. Boneh, J. Drake, B. Fisch, A. Gabizon. _Efficient polynomial commitment schemes for multiple points and polynomials._ ePrint 2020/081.

+ A. Gabizon, Z. J. Williamson, O. Ciobotaru. _PLONK: Permutations over Lagrange-bases for Oecumenical Noninteractive arguments of Knowledge._ ePrint 2019/953.

+ Ethereum Foundation. _KZG Ceremony._ ceremony.ethereum.org, 2023.
]

== Thank You

#align(center)[
  #text(size: 1.3em)[Questions?]

  #v(1em)

  _KZG gives us $O(1)$ proofs from a single algebraic trick:_ \
  _"if $f(z) = v$, then $(X - z) | (f(X) - v)$"_
]

// ============================================================
// BACKUP SLIDES
// ============================================================

#show: appendix

= Backup <touying:hidden>

== Security: Binding Property

#definition(title: "$(d+1)$-Strong Diffie-Hellman Assumption")[
  Given $(g_1, [tau]_1, [tau^2]_1, dots, [tau^d]_1)$ for random $tau$, no PPT adversary can output $(c, [1/(tau - c)]_1)$ for any $c in bb(F)_p$.
]

#pause

*Binding intuition*: if prover can open $C$ to two different values $v != v'$ at the same point $z$:

$ f(tau) - v = q(tau)(tau - z) quad "and" quad f(tau) - v' = q'(tau)(tau - z) $

Subtracting: $(v' - v) = (q(tau) - q'(tau))(tau - z)$, giving a non-trivial factor of a known polynomial evaluated at $tau$ → breaks $d$-SDH.

== Security: Knowledge Soundness (Sketch)

*Extraction argument* (in algebraic group model):

- Adversary outputs $C = [f(tau)]_1$ and valid proof $pi = [q(tau)]_1$
- Since adversary operates algebraically, $C$ is a linear combination of SRS elements
- Extractor reads the coefficients → recovers $f(X)$
- Pairing check $e(C - [v]_1, g_2) = e(pi, [tau - z]_2)$ ensures $f(z) = v$

#pause

*Formal model*: algebraic group model (AGM) of Fuchsbauer, Kiltz, Loss (EUROCRYPT 2018)

== Multi-Polynomial Batch Opening

_Extension_: batch open *multiple polynomials* $f_1, dots, f_m$ at possibly different points.

#pause

*Random linear combination technique*:

+ Verifier sends random $gamma in bb(F)_p$
+ Prover computes combined polynomial: $h(X) = sum_(j=1)^m gamma^(j-1) dot f_j (X)$
+ Reduce to single-polynomial batch opening of $h(X)$ at the union of all evaluation points

#pause

*Cost*:
- Proof: still $O(1)$ group elements
- Verifier: $O(m + t)$ scalar multiplications + 2 pairings
- #HL[Key to Plonk's efficiency]: 5+ polynomials opened in one batch

== KZG vs. Other Polynomial Commitments

#table(
  columns: (1.2fr, 1fr, 1fr, 1fr, 1fr),
  align: (left, center, center, center, center),
  stroke: none,
  table.header[*Scheme*][*Proof size*][*Verify*][*Setup*][*Assumption*],
  table.hline(),
  [*KZG*], [#pos[$O(1)$]], [#pos[$O(1)$]], [#con[trusted]], [$d$-SDH + pairing],
  [IPA/Bulletproofs], [$O(log n)$], [$O(n)$], [#pos[transparent]], [DLog],
  [FRI (STARK)], [$O(log^2 n)$], [$O(log^2 n)$], [#pos[transparent]], [hash],
  [Dory], [$O(log n)$], [$O(log n)$], [#pos[transparent]], [pairing],
  table.hline(),
)

#pause

*Trade-off spectrum*:
- #pos[KZG wins] on proof size and verifier cost
- #con[KZG loses] on trusted setup requirement
- FRI/IPA preferred when post-quantum or transparency is critical
