# Character personas — Agile Adventures 4

**Status:** V1 persona direction agreed with Rob, 21 December 2026. Reference for future narrative and interaction design, including [#130](https://github.com/rstebbens/AgileAventures4/issues/130). This does not replace the authoritative AA4_Narrative workbook for story, character IDs, dependencies, objectives, decisions or mechanical consequences. Reconcile its Characters tab and relevant narrative rows before implementing new content.

## Design principles

Characters should feel like different people, not the same voice delivering different information. Each has a rational motivation, a blind spot, a recognisable communication style, and room to develop as the organisation changes. Their habits are a source of humour and a coaching challenge, not a reason to force the player through long passages or tedious questions.

- Dave recognises what is happening and can react using existing dialogue, expressions, gestures or camera looks.
- Let the player deliberately change the way they engage: listen, interrupt or redirect, ask a better question, ask for evidence, challenge, or defer where appropriate.
- Not every interaction needs a choice, and not every choice needs a numerical effect. Discovery and changes in conversational direction can be meaningful.
- Preserve existing assets, committed decisions, prerequisites and consequences. Do not invent personality scores, automatic rewards or a new dialogue engine.
- Development below is a possible direction, not a promised timeline, automatic transformation or additional gameplay outcome. Exact sample wording and implementation require agreement during narrative design.

## Current core cast

### Dave — The bemused pragmatist (NPC001)
- **Role:** Player character and organisational coach.
- **Motivation:** Make sense of the dysfunction and help the business actually deliver.
- **Blind spot:** Can assume he knows better; his bluntness and impatience can get in the way.
- **Voice:** Curious, dry, sarcastic, perplexed; concise observations and pointed questions rather than management jargon. Not infallible.
- **Under pressure:** Raises an eyebrow, looks at the camera, facepalms or challenges a ridiculous claim. The player chooses his response.
- **Development:** Recognises his own assumptions and adapts his approach; does not simply become the all-knowing consultant.
- **Example voice:** “Right. Helpful.”

### Martin — The overconfident executive (NPC002)
- **Role:** Business stakeholder responsible for delivery.
- **Motivation:** Deliver the Christmas order, protect the business and demonstrate progress.
- **Blind spot:** Confuses issuing instructions and setting targets with providing direction or leadership.
- **Voice:** Urgent, confident, authoritative, sometimes dismissive; unaware of contradictions in his own demands.
- **Under pressure:** Repeats the target, asks for progress or pushes responsibility downwards. May reconsider when concrete consequences are made visible.
- **Useful approaches:** Ask what success looks like, show evidence, expose conflicting demands, explore trade-offs.
- **Development:** From commanding to listening; acknowledges the team's knowledge and the need to look across departments.
- **Example voice:** “We've given them a target. What else do they need?”

### Kevin — The reluctant expert (NPC003)
- **Role:** Factory technician.
- **Motivation:** Build bikes properly and get on with the work.
- **Blind spot:** Assumes nobody genuinely wants his opinion; may not volunteer useful context unless asked.
- **Voice:** Terse, literal, blunt and dryly funny. Can give yes/no answers to closed questions. When asked something meaningful, he offers technical insight rather than becoming permanently monosyllabic.
- **Under pressure:** Withdraws, answers literally or points out the practical absurdity. Dave recognises the difficulty rather than endlessly repeating closed questions.
- **Useful approaches:** Ask an open question, ask him to show the actual work, invite him to explain a problem or suggest a solution.
- **Development:** From answering only what he is asked to proactively offering observations and worker-led improvements.
- **Agreed interaction pattern — pulling teeth:** Short exchange, purposeful change of questioning, useful insight. Avoid forced repetitive one-word responses.
- **Illustrative dialogue:**
  > **DAVE:** Are there problems with the production process?  
  > **KEVIN:** Yes.  
  > **DAVE:** Right. Helpful.

  Possible player responses: “Can you elaborate?” / “Show me where things go wrong.” / “What frustrates you most about building these bikes?” Each should support a meaningful investigation, not three cosmetic versions of Continue.

### Suzy — The territorial organiser (NPC004)
- **Role:** Warehouse.
- **Motivation:** Keep track of the stock, make the warehouse orderly and keep interruptions manageable.
- **Blind spot:** Confuses organisation of her own department with efficient flow to the factory.
- **Voice:** Practical, defensive, occasionally flustered; precise about her system, human and recognisable when it fails her.
- **Under pressure:** Defends the layout she spent months establishing; frustrated by rework or extra administration.
- **Useful approaches:** Observe a real retrieval, ask who the warehouse serves, invite collaboration with the factory, recognise the work she has done.
- **Development:** From protecting her local system to organising around the needs of the wider flow.
- **Example voice:** “It took me six months to put everything in part number order!”

### Priya — The competitive salesperson (NPC005)
- **Role:** Sales and marketing.
- **Motivation:** Win business, meet sales targets and satisfy customer expectations.
- **Blind spot:** Confuses securing the order with delivering customer value; sees delivery as another department's responsibility.
- **Voice:** Direct, energetic, persuasive, defensive and impatient; proud of commercial success. Avoid ethnic stereotypes; her persona follows motivation and role.
- **Under pressure:** Defends her targets, shifts responsibility or highlights customer complaints.
- **Useful approaches:** Explore actual customer requirements and the relationship between accepted delivery, repeat business and her incentives; encourage direct collaboration.
- **Development:** From celebrating individual sales achievements to taking shared ownership of customer outcomes.
- **Example voice:** “I've sold them. Someone else needs to work out how to build them.”

### Helen — The enthusiastic number cruncher (NPC006)
- **Role:** Finance manager.
- **Motivation:** Understand and control expenditure, keep budgets on track, make her numbers explain the business.
- **Blind spot:** Can confuse the performance of a budget or individual measure with the performance of the whole organisation.
- **Voice:** Talkative, tangential, enthusiastic about detail; may answer a straightforward question with an entire financial history.
- **Under pressure:** Provides more detail, explains budget boundaries or defends her spreadsheet. Dave recognises when the explanation is becoming an obstacle.
- **Useful approaches:** Let her finish when useful, politely interrupt or redirect to the question, ask to see the relevant figures, compare costs across departments.
- **Development:** From explaining numbers to questioning what those numbers tell us about actual delivery.
- **Agreed interaction pattern — interruptible ramble:** Deliberately selective verbosity as a comic personality trait. Let the player decide whether to listen, redirect or inspect evidence, without requiring a queue of unnecessary dialogue clicks or losing essential clues.
- **Illustrative dialogue:**
  > **DAVE:** How much are we spending on recruitment?  
  > **HELEN:** Well, if you go back to 2019, before we moved to the new accounting system...  
  > *Dave slowly turns towards the camera.*

  Possible player responses: “Let Helen finish.” / “Sorry, Helen. How much?” / “Could you show me the figures instead?” Preserve necessary discovery, prerequisites and existing consequences across these routes. No punishment just for listening or automatic productivity reward for interruption.

### Paul — The enthusiastic questioning newcomer (NPC007)
- **Role:** Recruited factory worker; appears only when the existing hire arrives (10 elapsed days after unskilled commitment, 30 after skilled commitment). Same person on either route.
- **Motivation:** Make a good impression, prove his worth and understand the work.
- **Blind spot:** Assumes there must be a sensible reason for everything the company does.
- **Voice:** Optimistic, curious, agreeable and increasingly bewildered; short, innocent questions expose organisational absurdity. Experienced Paul questions from prior practice; inexperienced Paul questions to learn.
- **Under pressure:** Tries harder rather than questioning whether the work makes sense.
- **Useful approaches:** Ask what surprised him, invite comparisons with previous experience or what he has been taught, make it safe to question established methods, and listen to his fresh perspective.
- **Signature reaction:** Enthusiastic nod, followed by increasing confusion; Dave can recognise the absurdity with a camera look.
- **Potential development:** From eager newcomer to confident contributor or disengaged worker depending on the culture. Future themes: onboarding, psychological safety, standardisation versus autonomy, engagement and retention. No automatic personality or productivity effects.
- **Illustrative dialogue (not implemented):**
  > **PAUL:** Everyone's been really helpful. I've been shown three different ways to build the same bike.  
  > **DAVE:** Which one's correct?  
  > **PAUL:** Depends who I ask.  
  > *Dave looks towards the camera.*
- **Agreement:** Persona agreed with Rob, 22 December 2026; AA4_Narrative Characters NPC007 and C3-F14/F15. Gameplay dialogue remains a future narrative decision.

### Andrew — The cheerful old hand (NPC008)
- **Role:** Experienced bicycle technician; existing factory worker, with the company since it started. Proud of his craft and identified by small cuts and scars on his hands from working without protective gloves.
- **Backstory:** Has watched the company grow, seen colleagues come and go and survived plenty of management initiatives. He knows the business is dysfunctional, but enjoys the work, his colleagues and the banter. “It's not perfect, mate, but it's a laugh, innit?”
- **Motivation:** Enjoy his work, build decent bikes and have a laugh with his colleagues.
- **Blind spot:** Normalises dysfunction because it has always been there; treats injuries and poor working conditions as occupational hazards rather than problems worth addressing.
- **Voice:** Sociable, informal, loyal, mischievous and easy-going. Short anecdotes, banter and good-natured jokes; unlike Kevin, he readily shares information but may not recognise its significance.
- **Under pressure:** Makes a joke rather than complaining. Frustrated by broken tools, overtime and people borrowing his spanners.
- **Relationships:** Respects Kevin's technical knowledge but enjoys winding him up; takes Paul under his wing, inadvertently passing on bad habits; takes Martin's announcements with a pinch of salt.
- **Useful approaches:** Ask him to show how they work, explore why a hazard has become normal, ask what would make his day easier and act on practical worker suggestions.
- **Signature reaction:** Grins or shrugs off an absurdity; Dave can react with an existing camera look.
- **Potential development:** Keep his cheerful personality while raising his expectations of working conditions. He learns that liking the job and expecting better aren't mutually exclusive. No new personality stats or automatic rewards.
- **Illustrative dialogue (not implemented):**
  > **DAVE:** What happened to your hands?  
  > **ANDREW:** Occupational hazard, mate.  
  > **DAVE:** Don't you have protective gloves?  
  > **ANDREW:** Nah. We've got plasters, though. Well, we had some.  
  > *Andrew looks towards Kevin's bandaged hand.*  
  > **ANDREW:** He's used most of them.
- **Agreed suggestion:** “Any chance of some proper gloves? I'm running out of fingers.” — Andrew. Optional suggestion released one production day after the box opens, +5% capacity and visibly wears protective gloves immediately when confirmed. Confirmation never advances time, and only one suggestion decision can be confirmed per production day. See #154 and AA4_Narrative C4-S14.
- **Agreement:** Persona agreed with Rob, 24 December 2026; AA4_Narrative Characters NPC008 and C4-09/C4-S14. New dialogue/feature not yet implemented.

## Future and incidental characters

A persona is mandatory before a new speaking character's dialogue is implemented. Record a compact entry in this reference, confirm it with Rob and reconcile the narrative workbook. Existing unnamed factory workers should have concise, distinct voice notes before expanding their dialogue; do not assign unapproved names, personalities or narrative roles. An incidental speaker does not need a lengthy biography.

Template:

- **Name / stable narrative ID / role:**
- **Motivation — what they optimise or care about:**
- **Blind spot — what they overlook:**
- **Voice — how they speak, including rhythm and humour:**
- **Under pressure — how they respond to discovery or challenge:**
- **Useful player approaches — how the conversation can progress:**
- **Potential development — what might visibly change:**
- **Example voice / signature reaction:**
- **Agreement and narrative references:**

## Dialogue review checklist

- Would the speaker be recognisable if their name were removed?
- Is the length and rhythm appropriate to this particular character and situation?
- Where Dave recognises an unhelpful conversational habit, can the player do something meaningful?
- Is the player actively investigating or deciding, rather than just acknowledging scripted questions?
- Is the humour recognisable, without stereotypes or repetitive friction?
- Are discoveries, prerequisites, commitments and outcomes still accurate and reachable across all supported routes?
- Are examples, proposed changes and agreed content clearly separated? Has the owner approved new narrative/effects and has the workbook been reconciled before implementation?
