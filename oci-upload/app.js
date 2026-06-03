const state = {
  catalog: null,
  proofPack: null,
  pipelineRunning: false
};

const pipelineSteps = [
  {
    key: "object-storage",
    title: "Object Storage",
    buildMessage: catalog => `${catalog.items.length} catalog assets staged with raw titles, transcripts, rights, and tone tags.`
  },
  {
    key: "media-flow",
    title: "Media Flow",
    buildMessage: catalog => `${catalog.items.filter(item => item.metadataQuality !== "good").length} messy assets normalized for media workflow review.`
  },
  {
    key: "speech",
    title: "Speech",
    buildMessage: catalog => `${catalog.items.length} transcript snippets scanned for comfort-comedy cues.`
  },
  {
    key: "vision-language",
    title: "Vision / Language",
    buildMessage: catalog => `${countByStatus(catalog, "rejected")} titles flagged for rights, tone, runtime, or ad-safety issues.`
  },
  {
    key: "vector-search",
    title: "AI Vector Search",
    buildMessage: catalog => `${countAccepted(catalog)} candidate titles ranked against the channel theme.`
  },
  {
    key: "generative-ai",
    title: "Generative AI",
    buildMessage: () => "Lineup reasoning, seller talk track, proof metrics, and OCI architecture assembled."
  }
];

document.addEventListener("DOMContentLoaded", init);

async function init() {
  bindControls();
  try {
    const response = await fetch("classic_sitcom_comfort_catalog.json", { cache: "no-store" });
    if (!response.ok) {
      throw new Error(`Catalog request failed: ${response.status}`);
    }
    state.catalog = await response.json();
    renderCatalog();
    renderPipeline();
  } catch (error) {
    renderCatalogError(error);
  }
}

function bindControls() {
  document.getElementById("scenarioForm").addEventListener("submit", async event => {
    event.preventDefault();
    if (!state.catalog || state.pipelineRunning) return;
    await generateProofPack();
  });

  document.getElementById("resetBtn").addEventListener("click", () => {
    document.getElementById("scenarioForm").reset();
    state.proofPack = null;
    renderPipeline();
    document.getElementById("proofPack").classList.add("hidden");
    document.getElementById("proofPack").innerHTML = "";
    document.getElementById("pipeline").classList.add("hidden");
    document.getElementById("emptyState").classList.remove("hidden");
    setOutputActions(false);
  });

  document.getElementById("copyBtn").addEventListener("click", copyProofSummary);
  document.getElementById("exportBtn").addEventListener("click", exportProofPack);
}

function renderCatalog() {
  const catalog = state.catalog;
  const stats = document.getElementById("catalogStats");
  stats.innerHTML = `
    <span class="tag">${catalog.items.length} assets</span>
    <span class="tag">${countByStatus(catalog, "strong_fit")} strong</span>
    <span class="tag">${countByStatus(catalog, "conditional_fit")} conditional</span>
    <span class="tag">${countByStatus(catalog, "rejected")} rejected</span>
  `;

  document.getElementById("catalogSummary").innerHTML = `
    <div class="metric"><strong>${catalog.items.length}</strong><span>Total fictional assets</span></div>
    <div class="metric"><strong>${countAccepted(catalog)}</strong><span>Lineup candidates</span></div>
    <div class="metric"><strong>${countByStatus(catalog, "rejected")}</strong><span>Rejected with reasons</span></div>
  `;

  const rows = catalog.items
    .map(item => `
      <tr>
        <td>
          <span class="asset-title">${escapeHtml(item.rawTitle)}</span>
          <span class="asset-subtitle">${escapeHtml(item.normalizedSeries)}: ${escapeHtml(item.episodeTitle)}</span>
        </td>
        <td>${item.runtimeMinutes} min<br><span class="asset-subtitle">${escapeHtml(item.rating)}</span></td>
        <td>${escapeHtml(item.rights.status)}<br><span class="asset-subtitle">${escapeHtml(item.rights.region)}</span></td>
        <td><div class="tag-list">${item.toneTags.slice(0, 3).map(tag => `<span class="tag">${escapeHtml(tag)}</span>`).join("")}</div></td>
        <td><span class="fit-badge fit-${item.lineupFit.status}">${formatStatus(item.lineupFit.status)}</span></td>
      </tr>
    `)
    .join("");

  document.getElementById("catalogTable").innerHTML = rows;
}

function renderCatalogError(error) {
  document.getElementById("catalogSummary").innerHTML = `
    <div class="metric"><strong>Load failed</strong><span>${escapeHtml(error.message)}</span></div>
  `;
  document.getElementById("catalogTable").innerHTML = "";
}

function renderPipeline(activeKey = null, completeKeys = []) {
  const pipeline = document.getElementById("pipeline");
  if (!state.catalog) {
    pipeline.innerHTML = "";
    return;
  }

  pipeline.innerHTML = pipelineSteps
    .map(step => {
      const classes = [
        "pipeline-step",
        activeKey === step.key ? "active" : "",
        completeKeys.includes(step.key) ? "complete" : ""
      ].filter(Boolean).join(" ");
      return `
        <div class="${classes}">
          <strong>${escapeHtml(step.title)}</strong>
          <span>${escapeHtml(step.buildMessage(state.catalog))}</span>
        </div>
      `;
    })
    .join("");
}

async function generateProofPack() {
  state.pipelineRunning = true;
  setGenerateState(true);
  setOutputActions(false);
  document.getElementById("emptyState").classList.add("hidden");
  document.getElementById("proofPack").classList.add("hidden");
  document.getElementById("pipeline").classList.remove("hidden");

  const completeKeys = [];
  for (const step of pipelineSteps) {
    renderPipeline(step.key, completeKeys);
    await sleep(420);
    completeKeys.push(step.key);
    renderPipeline(null, completeKeys);
  }

  const scenario = readScenario();
  state.proofPack = buildProofPack(scenario, state.catalog);
  renderProofPack(state.proofPack);
  setOutputActions(true);
  setGenerateState(false);
  state.pipelineRunning = false;
}

function readScenario() {
  const form = document.getElementById("scenarioForm");
  const data = new FormData(form);
  return {
    customer: data.get("customer"),
    role: data.get("role"),
    goal: data.get("goal"),
    theme: data.get("theme"),
    constraints: data.getAll("constraints"),
    proofFocus: data.get("proofFocus")
  };
}

function buildProofPack(scenario, catalog) {
  const accepted = catalog.items
    .filter(item => item.lineupFit.status !== "rejected")
    .sort((a, b) => b.lineupFit.fitScore - a.lineupFit.fitScore);
  const rejected = catalog.items
    .filter(item => item.lineupFit.status === "rejected")
    .sort((a, b) => b.lineupFit.fitScore - a.lineupFit.fitScore);

  const blocks = accepted.reduce((acc, item) => {
    const block = item.lineupFit.programmingBlock || "General Comfort Rotation";
    acc[block] = acc[block] || [];
    acc[block].push(item);
    return acc;
  }, {});

  return {
    generatedAt: new Date().toISOString(),
    scenario,
    channel: {
      name: scenario.theme === "Classic Sitcom Comfort TV" ? "Pluto Comfort Classics" : scenario.theme,
      promise: "Familiar half-hour laughs for low-friction background viewing.",
      audience: "Viewers who want cozy, family-safe sitcoms during lunch, after work, and weekend mornings."
    },
    metrics: {
      assetsAnalyzed: catalog.items.length,
      lineupCandidates: accepted.length,
      rejectedWithReasons: rejected.length,
      demoAssumption: "Channel packaging prep moves from days of manual review to minutes of AI-assisted proof-pack generation."
    },
    blocks,
    rejected,
    architecture: [
      ["OCI Object Storage", "Catalog files, media assets, transcript artifacts"],
      ["OCI Media Flow", "Media workflow jobs, thumbnails, transcoding handoff"],
      ["OCI Speech, Vision, Language", "Transcripts, visual cues, entity and tone enrichment"],
      ["Oracle AI Vector Search", "Semantic retrieval across catalog, transcript, and tags"],
      ["OCI Generative AI", "Lineup rationale, promo copy, seller talk track, proof pack"]
    ],
    talkTrack: [
      `Open with the Pluto TV scale signal: hundreds of channels and thousands of on-demand titles make themed channel packaging a recurring operational workflow, not a one-off content task.`,
      `Name the before state: ${scenario.role} teams have to inspect messy metadata, transcript clues, rights windows, ratings, tone, and promo fit before a new FAST channel can be packaged.`,
      `Show the proof: this OCI demo stages a fictional catalog, simulates media processing, extracts metadata signals, filters risky assets, and generates a ${scenario.theme} lineup with transparent accepted and rejected reasoning.`,
      `Position OCI clearly: Object Storage and Media Flow handle the media workflow, OCI AI services enrich the assets, AI Vector Search retrieves theme-fit candidates, and OCI Generative AI assembles the seller-ready proof pack.`,
      `Be explicit about simulation: the prototype uses fictional sitcom assets and a simulated pipeline, but the architecture maps to real OCI services a Pluto TV POC could validate.`,
      `Propose the next POC: use 50 to 100 real cleared catalog items, compare AI-generated packaging recommendations against the current content-ops workflow, and measure prep time, metadata coverage, and editorial acceptance.`
    ]
  };
}

function renderProofPack(pack) {
  const proofPack = document.getElementById("proofPack");
  const lineupMarkup = Object.entries(pack.blocks)
    .map(([block, items]) => `
      <li class="lineup-item">
        <div class="lineup-topline">
          <div>
            <span class="lineup-title">${escapeHtml(block)}</span>
            <div class="lineup-meta">${items.length} candidate${items.length === 1 ? "" : "s"}</div>
          </div>
          <span class="fit-badge fit-${items[0].lineupFit.status}">${formatStatus(items[0].lineupFit.status)}</span>
        </div>
        ${items.map(item => `
          <p class="reason"><strong>${escapeHtml(item.normalizedSeries)}: ${escapeHtml(item.episodeTitle)}</strong> - ${escapeHtml(item.lineupFit.reason)}</p>
          <p class="lineup-meta">${item.runtimeMinutes} min, ${escapeHtml(item.rating)}, rights: ${escapeHtml(item.rights.region)} ${escapeHtml(item.rights.status)}</p>
        `).join("")}
      </li>
    `)
    .join("");

  const rejectedMarkup = pack.rejected
    .map(item => `
      <li class="rejected-item">
        <div class="lineup-topline">
          <span class="lineup-title">${escapeHtml(item.normalizedSeries)}: ${escapeHtml(item.episodeTitle)}</span>
          <span class="fit-badge fit-rejected">Rejected</span>
        </div>
        <p class="reason">${escapeHtml(item.lineupFit.reason)}</p>
        <p class="lineup-meta">${escapeHtml(item.rights.status)}, ${escapeHtml(item.adSafety)}, ${item.runtimeMinutes} min, ${escapeHtml(item.rating)}</p>
      </li>
    `)
    .join("");

  proofPack.innerHTML = `
    <section class="proof-section">
      <header><h3>Channel Concept</h3></header>
      <div class="concept-grid">
        <div class="concept-cell"><span>Name</span><strong>${escapeHtml(pack.channel.name)}</strong></div>
        <div class="concept-cell"><span>Audience</span><strong>${escapeHtml(pack.channel.audience)}</strong></div>
        <div class="concept-cell"><span>Promise</span><strong>${escapeHtml(pack.channel.promise)}</strong></div>
      </div>
    </section>

    <section class="proof-section">
      <header><h3>Proof Metrics</h3></header>
      <div>
        <div class="proof-metrics">
          <div class="proof-metric-cell"><span>Assets analyzed</span><strong>${pack.metrics.assetsAnalyzed}</strong></div>
          <div class="proof-metric-cell"><span>Lineup candidates</span><strong>${pack.metrics.lineupCandidates}</strong></div>
          <div class="proof-metric-cell"><span>Rejected with reasons</span><strong>${pack.metrics.rejectedWithReasons}</strong></div>
        </div>
        <p class="note">${escapeHtml(pack.metrics.demoAssumption)} Demo assumption, not measured production data.</p>
      </div>
    </section>

    <section class="proof-section">
      <header><h3>Lineup With Accepted Reasoning</h3></header>
      <div><ul class="lineup-list">${lineupMarkup}</ul></div>
    </section>

    <section class="proof-section">
      <header><h3>Rejected Titles</h3></header>
      <div><ul class="rejected-list">${rejectedMarkup}</ul></div>
    </section>

    <section class="proof-section">
      <header><h3>Target OCI Architecture</h3></header>
      <div>
        <div class="architecture">
          ${pack.architecture.map(([title, body]) => `
            <div class="arch-node">
              <strong>${escapeHtml(title)}</strong>
              <span>${escapeHtml(body)}</span>
            </div>
          `).join("")}
        </div>
        <p class="note">Target customer demo architecture for a real Pluto TV proof of concept.</p>
      </div>
    </section>

    <section class="proof-section">
      <header><h3>Paramount Meeting Talk Track</h3></header>
      <div><ol class="talk-track">${pack.talkTrack.map(point => `<li>${escapeHtml(point)}</li>`).join("")}</ol></div>
    </section>
  `;

  proofPack.classList.remove("hidden");
  proofPack.scrollTop = 0;
}

function setGenerateState(isGenerating) {
  const button = document.getElementById("generateBtn");
  button.disabled = isGenerating;
  button.textContent = isGenerating ? "Generating Proof Pack..." : "Generate Channel Proof Pack";
}

function setOutputActions(enabled) {
  document.getElementById("copyBtn").disabled = !enabled;
  document.getElementById("exportBtn").disabled = !enabled;
}

async function copyProofSummary() {
  if (!state.proofPack) return;
  const pack = state.proofPack;
  const text = [
    `AI Demo Builder Proof Pack: ${pack.channel.name}`,
    `Customer: ${pack.scenario.customer}`,
    `Goal: ${pack.scenario.goal}`,
    `Theme: ${pack.scenario.theme}`,
    `Assets analyzed: ${pack.metrics.assetsAnalyzed}`,
    `Lineup candidates: ${pack.metrics.lineupCandidates}`,
    `Rejected with reasons: ${pack.metrics.rejectedWithReasons}`,
    `Proof focus: ${pack.scenario.proofFocus}`,
    `Assumption: ${pack.metrics.demoAssumption}`
  ].join("\n");

  try {
    await navigator.clipboard.writeText(text);
    flashButton("copyBtn", "Copied");
  } catch {
    flashButton("copyBtn", "Copy failed");
  }
}

function exportProofPack() {
  if (!state.proofPack) return;
  const blob = new Blob([JSON.stringify(state.proofPack, null, 2)], { type: "application/json" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = "oci-seller-proof-pack.json";
  document.body.appendChild(link);
  link.click();
  link.remove();
  URL.revokeObjectURL(url);
  flashButton("exportBtn", "Exported");
}

function flashButton(id, text) {
  const button = document.getElementById(id);
  const original = button.textContent;
  button.textContent = text;
  window.setTimeout(() => {
    button.textContent = original;
  }, 1200);
}

function countByStatus(catalog, status) {
  return catalog.items.filter(item => item.lineupFit.status === status).length;
}

function countAccepted(catalog) {
  return catalog.items.filter(item => item.lineupFit.status !== "rejected").length;
}

function formatStatus(status) {
  return status.replace("_", " ").replace(/\b\w/g, letter => letter.toUpperCase());
}

function sleep(ms) {
  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
    return Promise.resolve();
  }
  return new Promise(resolve => window.setTimeout(resolve, ms));
}

function escapeHtml(value) {
  return String(value)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#039;");
}
