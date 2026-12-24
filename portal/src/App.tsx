import { useEffect, useMemo, useRef, useState } from "react";
import "./styles.css";
type AppInfo = { id: string; name: string; publisher: string; category: string; description: string; mark: string; tone: string };
const samples: AppInfo[] = [
  { id: "7-zip", name: "7-Zip", publisher: "Igor Pavlov", category: "Utilities", description: "Archive and compress files with a lightweight utility.", mark: "7z", tone: "violet" },
  { id: "git", name: "Git", publisher: "Git", category: "Developer tools", description: "Version control for projects and collaboration.", mark: "G", tone: "coral" },
  { id: "vscode", name: "Visual Studio Code", publisher: "Microsoft", category: "Developer tools", description: "A code editor for building and debugging applications.", mark: "VS", tone: "blue" },
];
const categories = ["All apps", "Utilities", "Developer tools"] as const;
type View = "Discover" | "My apps" | "Activity";
export default function App() {
  const [view, setView] = useState<View>("Discover");
  const [query, setQuery] = useState("");
  const [category, setCategory] = useState<string>("All apps");
  const [selected, setSelected] = useState<AppInfo | null>(null);
  const dialogRef = useRef<HTMLDialogElement>(null);
  useEffect(() => { if (selected && dialogRef.current && !dialogRef.current.open) dialogRef.current.showModal(); }, [selected]);
  const results = useMemo(() => samples.filter((app) => (category === "All apps" || app.category === category) && `${app.name} ${app.publisher} ${app.category}`.toLowerCase().includes(query.trim().toLowerCase())), [query, category]);
  const navigate = (next: View) => { setView(next); setSelected(null); };
  return (
    <div className="shell">
      <aside className="sidebar">
        <div className="brand"><span className="brand-mark" aria-hidden="true">◆</span><div><strong>App Store</strong><small>Enterprise workspace</small></div></div>
        <nav aria-label="Main navigation">
          {(["Discover", "My apps", "Activity"] as View[]).map((item) => <button key={item} className={view === item ? "nav-item active" : "nav-item"} aria-current={view === item ? "page" : undefined} onClick={() => navigate(item)}><span aria-hidden="true">{item === "Discover" ? "◈" : item === "My apps" ? "▦" : "◷"}</span>{item}</button>)}
        </nav>
        <div className="side-note"><span className="eyebrow">WORKSPACE PREVIEW</span><p>A first look at a simpler way to find your tools.</p><span>Sample data only</span></div>
      </aside>
      <main className="main">
        <header className="topbar"><span>Enterprise App Store</span><span className="preview">● &nbsp; UI preview</span></header>
        <div className="notice" role="note"><strong>Preview mode</strong> · Apps and statuses are examples. No account, device or backend is connected; install, update and uninstall are unavailable.</div>
        {view === "Discover" ? (
          <div className="content">
            <section className="hero"><div><span className="eyebrow">YOUR WORKSPACE, SIMPLIFIED</span><h1>Find the tools<br />to do your best work.</h1><p>Explore the app-store experience. These examples are not an approved catalogue.</p></div><div className="hero-art" aria-hidden="true"><span>✦</span><i></i><b>▦</b></div></section>
            <div className="section-head"><div><span className="eyebrow">EXPLORE</span><h2>Discover apps</h2><p>Browse by category or search for a tool.</p></div></div>
            <div className="tools"><label className="search"><span aria-hidden="true">⌕</span><span className="sr-only">Search apps</span><input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Search apps or publishers" type="search" /></label><div className="filters" aria-label="Filter by category">{categories.map((item) => <button key={item} type="button" aria-pressed={category === item} className={category === item ? "chip selected" : "chip"} onClick={() => setCategory(item)}>{item}</button>)}</div></div>
            <p className="result-count" aria-live="polite">{results.length} {results.length === 1 ? "example" : "examples"}</p>
            <div className="grid">{results.map((app) => <article className="card" key={app.id}><div className={`app-icon ${app.tone}`} aria-hidden="true">{app.mark}</div><div className="card-copy"><span className="card-category">{app.category}</span><h3>{app.name}</h3><p className="publisher">{app.publisher}</p><p>{app.description}</p></div><button className="detail-button" type="button" onClick={() => setSelected(app)} aria-label={`View details for ${app.name}`}>View details <span aria-hidden="true">→</span></button></article>)}</div>
            {results.length === 0 && <div className="empty"><h3>No examples found</h3><p>Try another search or category.</p><button type="button" onClick={() => { setQuery(""); setCategory("All apps"); }}>Clear filters</button></div>}
          </div>
        ) : <section className="content placeholder"><span className="eyebrow">COMING LATER</span><h1>{view}</h1><p>{view === "My apps" ? "Installed apps and available updates will appear here when a device service is connected." : "Requests and their progress will appear here when a job service is connected."}</p><p>No device status or activity is available in this preview.</p><button className="detail-button" onClick={() => navigate("Discover")}>Explore examples →</button></section>}
      </main>
      {selected && <dialog ref={dialogRef} className="drawer" onClose={() => setSelected(null)} aria-labelledby="detail-title">
        <button className="close" type="button" onClick={() => dialogRef.current?.close()} aria-label="Close details">×</button>
        <div className={`app-icon large ${selected.tone}`} aria-hidden="true">{selected.mark}</div>
        <span className="eyebrow">EXAMPLE APP · {selected.category.toUpperCase()}</span>
        <h2 id="detail-title">{selected.name}</h2>
        <p className="publisher">{selected.publisher}</p>
        <p>{selected.description}</p>
        <div className="detail-note"><strong>Not connected</strong><p>Availability, version, eligibility and installation status must come from the service. This example does not authorize an action.</p></div>
        <div className="actions"><button disabled>Install</button><button disabled>Update</button><button disabled>Uninstall</button></div>
        <p className="muted">Actions are disabled in this UI preview.</p>
      </dialog>}
    </div>
  );
}