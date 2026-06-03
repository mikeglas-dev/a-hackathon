# AI Demo Builder for OCI Sellers

Mode: Hackathon / Demo

## One-Line Pitch

AI Demo Builder helps Oracle field engineers create customer-specific OCI AI demos in minutes. The flagship scenario generates a Pluto TV content operations proof pack for launching a new "Classic Sitcom Comfort TV" FAST channel.

## Problem Statement

Oracle sellers need to prove OCI AI is useful for a customer's actual workflow, not just describe OCI services in abstract terms. For a media customer like Paramount's Pluto TV, the seller needs to show how OCI can help content operations package a themed FAST channel from a messy catalog.

Today, a field engineer would likely assemble that proof manually: research the customer, understand the media workflow, map the workflow to OCI services, create a fictional or sample catalog, design an architecture, write a talk track, and prepare a demo narrative. That prep can take days and still come out generic.

The demo proves a narrower pain:

> Reduce channel packaging prep from days of manual review to minutes of AI-assisted proof-pack generation.

## Target User

Primary user: Oracle field engineer or OCI seller.

Customer scenario: Pluto TV content operations at Paramount.

The Oracle user is trying to win a customer conversation by showing a credible, customer-specific OCI AI proof. The Paramount / Pluto TV scenario is the hero example, not the only possible customer.

## Demand Evidence

This is a hackathon prototype, so we should be honest about what is evidence and what is an assumption.

Public scale signal: Pluto TV publicly describes itself as a free streaming television service with hundreds of live linear channels and thousands of on-demand titles, distributed globally and programmed across many categories. That scale makes content packaging, metadata consistency, channel creation, and promo generation believable recurring operational work.

Sources:

- Paramount Press Express: Pluto TV overview - https://www.paramountpressexpress.com/pluto-tv/page/about-pluto-tv
- Paramount Press Express: Pluto TV categories - https://www.paramountpressexpress.com/pluto-tv/categories
- Oracle docs: OCI Media Flow overview - https://docs.oracle.com/en-us/iaas/Content/dms-mediaflow/media-flow-overview.htm

Demo assumption: the prototype uses fictional Pluto-style catalog data and estimated time savings. Any "days to minutes" claim should be labeled as a demo assumption, not measured production data.

## Status Quo

Without this app, an Oracle field engineer preparing a media AI demo likely does some mix of:

- manually reading customer notes and public pages
- searching internal OCI reference material
- choosing which OCI services fit the use case
- inventing a plausible media workflow
- building a slide or architecture diagram
- writing demo instructions and a customer talk track
- manually explaining why the demo applies to the customer

The painful part is not one task. It is the translation layer between "OCI has AI services" and "here is a working proof that matters to Pluto TV content operations."

## Recommended Product

Build AI Demo Builder as a structured OCI sales-demo workflow, not a general chatbot.

The seller chooses the demo inputs interactively:

- Customer: Paramount / Pluto TV
- Role helped: Content Operations
- Business goal: Create a new themed FAST channel
- Channel theme: Classic Sitcom Comfort TV
- Constraints: family-friendly, US rights, ad-safe, 30-minute episodes, background viewing
- Proof focus: show faster channel packaging using OCI AI

Then the seller clicks:

> Generate Channel Proof Pack

The app transforms a messy fictional 12-item sitcom catalog into a polished proof pack.

## Demo Data

Use a prebuilt fictional Pluto-style catalog of 12 sitcom assets.

Each asset should include:

- inconsistent title metadata
- sparse or messy descriptions
- short fake transcript snippets
- rating, runtime, and rights region
- tone tags
- ad-safety notes
- enough ambiguity that the app has to accept some titles and reject others

Include a few bad-fit items:

- expired rights
- unknown region
- wrong tone
- not family-friendly
- too long or not sitcom-like

This makes the accepted/rejected reasoning feel real.

## Core Demo Flow

1. Seller opens the app.
2. Seller selects the Paramount / Pluto TV scenario.
3. Seller chooses "Create a new themed FAST channel."
4. Seller chooses "Classic Sitcom Comfort TV."
5. Seller reviews the messy 12-item catalog.
6. Seller clicks "Generate Channel Proof Pack."
7. Interactive pipeline trace runs:
   - Object Storage
   - Media Flow
   - Speech
   - Vision / Language
   - AI Vector Search
   - Generative AI
8. Proof pack appears.
9. Seller opens the OCI architecture diagram and Paramount meeting talk track.

## Proof Pack Output

The most important generated sections are:

### 1. Lineup With Accepted / Rejected Reasoning

This proves the app understood the catalog and constraints.

Accepted examples should explain:

- why the title fits Classic Sitcom Comfort TV
- why it is suitable for background viewing
- why the rating and rights constraints are acceptable
- which programming block it belongs in

Rejected examples should explain:

- expired or missing rights
- not ad-safe
- wrong tone
- not family-friendly
- not a strong fit for comfort sitcom programming

### 2. Seller Talk Track for the Paramount Meeting

This proves the product helps the Oracle field engineer.

The talk track should include:

- opening pain statement
- customer-specific before / after
- how OCI services map to the workflow
- what the prototype proves
- what is simulated versus real
- suggested next-step POC

### 3. OCI Architecture Diagram

Label it as:

> Target customer demo architecture for a real Pluto TV proof of concept.

Suggested architecture:

- OCI Object Storage stores media assets and catalog files
- OCI Media Flow processes media workflow jobs
- OCI Speech generates transcripts
- OCI Vision / Language enrich metadata and tags
- Oracle AI Vector Search supports semantic retrieval over catalog and transcripts
- OCI Generative AI creates the proof pack, lineup rationale, promo copy, and seller talk track
- App layer presents the seller workflow and proof-pack UI

### 4. Interactive Pipeline Trace

Label it as:

> What this prototype simulates and demonstrates.

The trace should animate each stage and show a short artifact produced at each step, so judges can verify the work:

- catalog loaded
- simulated transcript extracted
- tags normalized
- unsuitable items filtered
- lineup generated
- proof pack assembled

## Differentiation

This is better than pasting the catalog into ChatGPT because it is a repeatable OCI sales-demo workflow, not a blank prompt box.

Differentiators:

- OCI-specific architecture mapping
- structured media pipeline trace
- accepted/rejected catalog reasoning
- seller-ready Paramount meeting output
- repeatable demo workflow that can be reused for other customers and industries

The durable version would learn from repeated seller demos: which customer patterns appear often, which OCI services fit which workflows, and which proof-pack structures win customer follow-up.

## Rubric Mapping

### Demand Reality & Problem Severity - 25%

Specific problem: Oracle field engineers need customer-specific proof that OCI AI can solve a real workflow.

Specific pain: demo prep requires manual research, service mapping, architecture stitching, and customer-specific storytelling.

Customer scenario: Pluto TV content operations creating a themed FAST channel from a large content catalog.

### Target Customer & Market Scope - 20%

First user: Oracle field engineer / OCI seller.

Initial customer scenario: Paramount / Pluto TV content operations.

Market scope: the same seller workflow can apply to many OCI AI sales situations where a customer needs a concrete proof instead of a generic AI pitch.

### Solution Fit & Product Design - 20%

Before: seller manually prepares a generic demo.

After: seller interactively configures the customer scenario and generates a customer-specific proof pack.

Key action: Generate Channel Proof Pack.

### Technical Execution & Demo Proof - 20%

Must include:

- live web app URL
- clear demo steps
- prebuilt fictional catalog
- visible pipeline trace
- generated proof pack
- source code and instructions
- explicit labels for simulated versus real OCI components

### Differentiation & Investment Readiness - 15%

The app is a repeatable OCI demo builder. The first wedge is media and entertainment, but the structure can expand to healthcare, financial services, retail, manufacturing, and public sector scenarios.

The next version should prove whether Oracle sellers would reuse this for real customer meetings and whether generated proof packs increase follow-up POC conversion.

## Build Scope

Hackathon MVP:

- single-page web app
- interactive scenario form
- 12-item fictional catalog
- Generate Channel Proof Pack button
- animated pipeline trace
- generated proof pack output
- architecture diagram section
- seller talk track section
- export or copy summary

Do not build:

- real video processing
- real Paramount integration
- real rights management
- full OCI provisioning
- multi-customer scenario library

## Open Questions

- Will the app call a real LLM API, or use deterministic generated output for reliability?
- Should the architecture diagram be rendered with HTML/CSS, Mermaid, or a canvas/SVG component?
- Should the submission emphasize the Oracle seller as the user, or lead with Pluto TV content ops and reveal the seller workflow second?
- What deployment target will provide the live demo URL?

## Success Criteria

The demo succeeds if a judge can open the app and understand within 60 seconds:

- who has the problem
- what they do today
- why it is painful
- what the app generates
- how OCI AI fits the workflow
- why the output is more useful than a generic chatbot response

The "wow" moment succeeds if the generated lineup shows clear accepted/rejected reasoning and the seller talk track feels specific to Paramount / Pluto TV.

## The Assignment

Before implementation, create the 12-item fictional sitcom catalog and mark each item as one of:

- strong fit
- conditional fit
- rejected

For each rejected item, write the exact reason. This catalog is the spine of the demo. If the data is sharp, the generated proof pack will feel sharp.

Second assignment: ask one Oracle field engineer what they currently do when preparing a customer-specific OCI AI demo. Capture the tools they open, how long it takes, and what they wish they had at the end.

## What I Noticed

The strongest decision in this session was keeping the product as an Oracle seller tool instead of turning it into a generic media operations product. That makes the hackathon story more coherent: Oracle needs to sell OCI AI, field engineers need credible proof, and Pluto TV gives the demo a concrete media workflow.

The second strong decision was choosing accepted/rejected lineup reasoning as the proof-pack centerpiece. That forces the app to demonstrate judgment, not just generate polished copy.
