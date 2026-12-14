# Licence findings: external sources (Q7)

Not legal advice. Facts for the engineer to decide on; no recommendation is made. This is not a legal opinion; a lawyer should confirm before M5.

## E1. GPL-2.0 text: "work based on the Program" includes translation
- Source: https://www.gnu.org/licenses/old-licenses/gpl-2.0.html, section 0.
- Quote: "a work containing the Program or a portion of it, either verbatim or with modifications and/or translated into another language. (Hereinafter, translation is included without limitation in the term 'modification'.)"
- Quote (s.0): "Activities other than copying, distribution and modification are not covered by this License; they are outside its scope. The act of running the Program is not restricted".
- Quote (s.2 end): "mere aggregation of another work not based on the Program with the Program ... on a volume of a storage or distribution medium does not bring the other work under the scope of this License."
- Quote (s.2): "the intent is to exercise the right to control the distribution of derivative or collective works based on the Program."
- Confidence: High (primary text, fetched directly).

## E2. GPL FAQ on translating code to another language
- Source: https://www.gnu.org/licenses/gpl-faq.html#TranslateCode ("What does the GPL say about translating some code to a different programming language?").
- Quote: "Under copyright law, translation of a work is considered a kind of modification. Therefore, what the GPL says about modified versions applies also to translated versions. The translation is covered by the copyright on the original program."
- Fact: a Dart/Rust transcription of `proto.h` structures is a "translation" in the FAQ's sense only if what is copied is protected expression (see E5, E7).
- Confidence: High.

## E3. GPL FAQ on communication between separate programs
- Source: https://www.gnu.org/licenses/gpl-faq.html (entry on pipes and sockets, "GPLInProprietarySystem"/linking section).
- Quote: "pipes, sockets and command-line arguments are communication mechanisms normally used between two separate programs. So when they are used for communication, the modules normally are separate programs. But if the semantics of the communication are intimate enough, exchanging complex internal data structures, that too could be a basis to consider the two parts as combined into a larger program."
- Fact: Ostoja M5 would talk to the Supla server over a socket as a separate program. It would exchange the protocol's wire structures, not the server's internal data structures. The FAQ passage is about two programs under common distribution; I did not find it addressing a third-party client of a GPL server explicitly.
- Confidence: Medium (quote exact; applicability is an interpretation).

## E4. GPL FAQ has no entry on header files or clean-room
- Searched the fetched FAQ text (154 KB) for "header file" and "clean room"; no match. The FAQ does not state a rule for header files or for reimplementing a protocol. Gap: no FSF statement found on whether struct layouts in a header are protected.
- Confidence: Medium (text search of one fetched copy; the page was fetched once).

## E5. EU Directive 2009/24/EC: expression only, interoperability exceptions
- Source (text via UK legislation mirror of the adopted Directive): https://www.legislation.gov.uk/eudr/2009/24/body/adopted?view=plain. The EUR-Lex pages returned empty content to the fetch tool (JavaScript), so the official EUR-Lex URL https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32009L0024 was NOT read; check against it.
- Art. 1(2): "Protection in accordance with this Directive shall apply to the expression in any form of a computer program." and "Ideas and principles which underlie any element of a computer program," are not protected (the quote was truncated by the fetch tool; the standard text continues "including those which underlie its interfaces, are not protected by copyright").
- Art. 6(1): decompilation without authorisation is allowed where "those acts are confined to the parts of the original program which are necessary in order to achieve interoperability"; the other conditions (a licensee, information not previously readily available) are paraphrased from a search summary, not read.
- Art. 6(2): the information obtained may not be "used for goals other than to achieve the interoperability" of the independent program, nor given to others except when necessary for that, nor used for a substantially similar program. (Only the first clause was quoted verbatim.)
- Art. 6(3) (Berne-style limit): not to be applied so as to prejudice "the rightholder's legitimate interests".
- Fact: Art. 6 concerns decompilation of object code. Ostoja has the GPL source, so decompilation is not the relevant route; the Article matters as evidence of the EU policy that interfaces' ideas and principles are free. Art. 5(3) (observe, study, test a running program) was not read in full; a Bird & Bird extract cites "indispensable to obtain the information necessary to achieve the interoperability of an independently created" program under 5(3) per a search snippet (low reliability).
- Confidence: Medium (partial verbatim text, secondary mirror, key quotes truncated).

## E6. CJEU C-406/10 SAS Institute v World Programming (2 May 2012)
- Source: the judgment text was not retrievable (EUR-Lex and curia pages render by JavaScript). Secondary: https://en.wikipedia.org/wiki/SAS_Institute_Inc_v_World_Programming_Ltd and https://www.scl.org/2436-sas-v-wpl-no-copyright-says-ecj/ (the SCL fetch returned 403; its title and the search snippet were used).
- Quote (as relayed): "The functionality of a computer program (and the programming language and format of data files) do not constitute forms of expression of that program, and so are not protected by copyright." The fetch summary: licensed users may study and test a program to learn its ideas and principles "on condition that that person does not infringe the exclusive rights of the copyright owner."
- Limit stated in the commentary: reproducing expression, for instance text of a manual, can infringe if it "constitutes the expression of the intellectual creation of the author". World Programming had no access to SAS's source code and worked from observing behaviour and the manual.
- Fact: SAS concerned a program's functionality and file formats with no source access. Ostoja has the GPL source and header in hand; the ruling does not address copying a source header file verbatim, and the commentary says excluding functionality does not make copying of expression safe.
- Confidence: Medium (secondary sources only; the primary judgment was not read). UK follow-up: https://caselaw.nationalarchives.gov.uk/ewhc/ch/2013/69 (not read).

## E7. Are constants, struct layouts and ids copyrightable? (what the sources support)
- No source I could read answers this directly for proto.h. What the sources do say:
  - EU: Art. 1(2) protects "expression", not ideas and principles (including interfaces, standard text); SAS says functionality and data file formats are not expression (E5, E6).
  - GPL FAQ: translation of the code is a modification (E2), so the question reduces to whether the copied material is protected expression.
  - Oracle v Google (US, contrast): named in the sources list but NOT fetched; no claim made here. Gap.
- Local fact bearing on it: the Supla wire format is defined by C structs with fixed numeric call ids and sizes (`how-protocol-works.md`: `call_type == 67` is `SUPLA_DS_CALL_REGISTER_DEVICE_C`). A struct layout and a numeric id are required by the wire format; comments, naming, macro structure and the file's organisation are the author's choices. Whether either is expression is a legal question unanswered by the sources gathered.
- Confidence: Low (inference from the above, no authority on point gathered).

## E8. Clean-room practice
- Source: https://en.wikipedia.org/wiki/Clean-room_design (secondary).
- Quotes: one person examines the system and writes a specification, then "a team with no connection to the original examiners" implements it; "This specification is then reviewed by a lawyer to ensure that no copyrighted material is included."; it is "usually employed as best practice, but not strictly required by law"; it is "useful as a defense against copyright infringement" and "not a defense against patents". First accepted by a US court in NEC v. Intel (1990).
- Typical elements (from this and general practice): separate spec writer and implementer, written spec with a review step, recorded provenance. The Wikipedia text did not describe formal record-keeping (it says so itself in the fetch summary); provenance records are my general-knowledge addition, not sourced.
- Fact specific to Ostoja: the Ostoja project already has people who have read `proto.h` (M1 research mentions it; `docs/` files mention proto.h/srpc). Any clean-room set-up would have to deal with that contamination. Whether the same people can be both "spec writer" and "implementer" is the engineer's decision.
- Confidence: Medium (secondary source for the definition).

## E9. Apache-2.0 and GPL-2.0 compatibility
- Source: https://www.apache.org/licenses/GPL-compatibility.html (fetched; summarised by the fetch tool): the FSF "has never considered the Apache License to be compatible with GPL version 2", citing its patent termination and indemnification provisions; Apache-2.0 is compatible with GPLv3, one direction only (Apache code may go into a GPLv3 work; GPLv3 code may not go into an Apache-licensed work).
- FAQ definition: https://www.gnu.org/licenses/gpl-faq.html#WhatIsCompatible "In order to combine two programs (or substantial parts of them) into a larger work, you need to have permission to use both programs in this way. If the two programs' licenses permit this, they are compatible."
- GPL FAQ matrix (compat. matrix on the FAQ page): "GPLv2 or later" copied code may be combined into GPLv3 work; "GPLv2 only" cannot go into GPLv3. Supla headers say "2 or later" (L1), which therefore opens the GPLv3 route for the Supla-derived part.
- Facts for the decision: if Ostoja copies or ports GPL-2.0(+) code into an Apache-2.0 codebase, the result as a whole could be distributed only under GPL terms (GPL-2.0 s.2: derivative works under "this License"); Apache-2.0 files could remain Apache-licensed in a combined GPL work but the combination is GPL. The gnu.org license-list page timed out and was not read.
- Confidence: Medium-High for the FSF/ASF positions (the ASF page is a secondary statement of FSF view; the fetch tool's summary, not verbatim).

## E10. Supla publishes a separate protocol spec?
- `docs.supla.org` did not resolve from this machine (DNS failure) and `github.com/SUPLA/supla-docs` returned 404; the existence and licence of a separate spec on those URLs is therefore UNVERIFIED. The only spec-like document found is `how-protocol-works.md` (L3), which points to `proto.h`.
- Confidence: High that nothing was found in local copies; unknown for the web.

## Gaps
- Primary text of Directive recitals 10-15, Art. 5(3) and of the CJEU judgment not read (EUR-Lex and curia are JavaScript pages). Check at eur-lex.europa.eu (CELEX 32009L0024, 62010CJ0406).
- No authority found on header files or struct layouts as expression; Oracle v Google not read.
- docs.supla.org and supla-docs unreachable; a Supla forum or CLA statement on third-party protocol use not searched.
- GPL licence-list and GPLv3 text not read.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Patents: clean-room is "not a defense against patents" | Wikipedia clean-room | Question is copyright; no Supla patent information gathered | Patent risk added to scope |
| 2 | SAS v WPL US jury award on manual copying | Wikipedia SAS | US case, different law and about a manual | Ostoja copies Supla docs text |
| 3 | AGPL/network-use clauses | GPL FAQ | Supla is GPL-2.0, not AGPL | Supla moves to AGPL |

## Actor Relevance

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Tech lead / decision maker | High | Porting translates GPL text, so Apache-2.0 does not hold for ported files; FSF does not count Apache-2.0 as GPL-2.0 compatible, only GPLv3 |
| Planner (M5 design) | Medium | Only `proto.h` defines the wire format; prose doc defers to it; clean-room would need a spec from behaviour and a contamination plan |
