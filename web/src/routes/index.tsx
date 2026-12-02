import { createFileRoute } from '@tanstack/react-router'
import { Button } from '~/components/Button'
import { CopyButton } from '~/components/CopyButton'
import { MenuBarClock } from '~/components/MenuBarClock'
import { mockQrPath, mockQrSize } from '~/components/mockQr'
import { siteURL, socialMeta } from '~/routes/__root'
import { useEffect, useRef, useState } from 'react'
import styles from '~/components/Home.module.css'

const structuredData = {
  '@context': 'https://schema.org',
  '@type': 'SoftwareApplication',
  name: 'Lokal',
  applicationCategory: 'DeveloperApplication',
  operatingSystem: 'macOS 15 or later',
  url: siteURL + '/',
  downloadUrl: siteURL + '/download',
  installUrl: siteURL + '/download',
  softwareHelp: 'https://github.com/sigurdarson/lokal#readme',
  license: 'https://opensource.org/licenses/MIT',
  isAccessibleForFree: true,
  offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
  author: { '@type': 'Person', name: 'G. Sigurdarson', url: 'https://sigurdarson.is' },
  description:
    'A free, open source macOS menu bar app that lists your localhost ports, the process behind each one, and the project it belongs to.',
}

export const Route = createFileRoute('/')({
  head: () => ({
    ...socialMeta('Lokal: see what is running on localhost', structuredData.description, '/'),
    scripts: [{ type: 'application/ld+json', children: JSON.stringify(structuredData) }],
  }),
  component: Home,
})

const brew = 'brew install sigurdarson/tap/lokal'

function Home() {
  return (
    <>
      <section className={styles.hero}>
        <h1 className={styles.title}>See what is running on localhost.</h1>
        <p className={styles.lede}>
          Lokal lists every port your machine is listening on, the process behind it, and the project it belongs to.
          See what each server is serving and what it costs, open it on your phone, or kill it.
        </p>
        <div className={styles.actions}>
          <Button render={<a href="/download" />} data-umami-event="download">
            Download for macOS
          </Button>
          <div className={styles.brew}>
            <span>$</span>
            <code>{brew}</code>
            <CopyButton text={brew} />
          </div>
        </div>
        <p className={styles.requirements}>macOS 15 or later on Apple silicon. Signed and notarized. No account, no telemetry.</p>
      </section>

      <Showcase />

      <section className={styles.outcomes} id="what-it-does">
        <div className={styles.outcomesIntro}>
          <h2 className={styles.outcomesTitle}>Everything listening, with the context you actually need.</h2>
          <p className={styles.outcomesLede}>
            Dev servers, databases, containers and the odd forgotten process pile up over a day. Lokal shows what is
            listening, which project each port belongs to and whether it is answering, and puts the actions you would
            otherwise open a terminal for one click away.
          </p>
        </div>
        <div className={styles.outcomesGrid}>
          <Feature title="Grouped by project">
            Each port resolves to its manifest and git root, so <code>node</code> on 5173 reads as <em>shop / web</em>.
          </Feature>
          <Feature title="Knows your services">
            Postgres, Redis, Vite, Rails, Docker containers and more, from one JSON file anyone can extend.
          </Feature>
          <Feature title="Details at a glance">
            Click a row for its page title and HTTP status, uptime, CPU and memory, and the command that started it.
            Reveal it in Finder, open your editor, or kill it.
          </Feature>
          <Feature title="Open it on your phone">
            Servers listening on your network get a QR code for your Mac's address. It is generated on your Mac.
          </Feature>
          <Feature title="Know when it stops">
            Watch a port and it stays in the panel while it is down. Lokal notifies you when it stops, not when it
            restarts.
          </Feature>
          <Feature title="Quiet by default">
            Inspectors, internal sockets and apps like Spotify fold away. Lokal scans only while the panel is open,
            unless you watch a port. No telemetry.
          </Feature>
        </div>
      </section>
    </>
  )
}

function Feature({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <div className={styles.outcome}>
      <h3 className={styles.outcomeTitle}>{title}</h3>
      <p className={styles.outcomeBody}>{children}</p>
    </div>
  )
}

/** The top-right corner of a Mac screen, zoomed in: the menu bar with Lokal active, and the panel hanging from it. */
function Showcase() {
  return (
    <div className={styles.showcase}>
      <section className={styles.screen} aria-label="Interactive preview of the Lokal panel open from the macOS menu bar">
        <div className={styles.menubar}>
          <div className={styles.menubarLeft}>
            <span className={styles.menubarApp}>Finder</span>
            <span>File</span>
            <span>Edit</span>
            <span>View</span>
            <span>Go</span>
            <span>Window</span>
            <span>Help</span>
          </div>
          <div className={styles.menubarRight}>
            <span className={styles.statusItemActive}>
              <LokalGlyph />
            </span>
            <span>
              <WifiGlyph />
            </span>
            <span>
              <BatteryGlyph />
            </span>
            <MenuBarClock className={styles.clock} />
          </div>
        </div>
        <div className={styles.desktop}>
          <MockPanel />
        </div>
      </section>
    </div>
  )
}

function LokalGlyph() {
  return (
    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.75" strokeLinecap="round" aria-hidden="true">
      <path d="M12 10.5C11.1716 10.5 10.5 11.1716 10.5 12C10.5 12.8284 11.1716 13.5 12 13.5C12.8284 13.5 13.5 12.8284 13.5 12C13.5 11.1716 12.8284 10.5 12 10.5ZM12 10.5V2" />
      <circle cx="12" cy="12" r="10" />
      <path d="M15 8C19.0571 8.52165 22 10.0733 22 11.9063C22 14.1672 17.5228 16 12 16C6.47715 16 2 14.1672 2 11.9063C2 10.0733 4.94289 8.52165 9 8" />
    </svg>
  )
}

function WifiGlyph() {
  return (
    <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" aria-hidden="true">
      <path d="M1.5 6.2a10 10 0 0 1 13 0M4 8.8a6.2 6.2 0 0 1 8 0M6.4 11.4a2.6 2.6 0 0 1 3.2 0" />
      <circle cx="8" cy="13.4" r="0.9" fill="currentColor" stroke="none" />
    </svg>
  )
}

function BatteryGlyph() {
  return (
    <svg width="22" height="12" viewBox="0 0 22 12" fill="none" stroke="currentColor" strokeWidth="1.2" aria-hidden="true">
      <rect x="0.6" y="0.6" width="17.8" height="10.8" rx="2.4" />
      <rect x="2.2" y="2.2" width="11.5" height="7.6" rx="1.2" fill="currentColor" stroke="none" />
      <path d="M19.6 4v4a1.6 1.6 0 0 0 0-4z" fill="currentColor" stroke="none" />
    </svg>
  )
}

type MockEntry = {
  id: string
  group: string
  label: string
  chip?: string
  port: string
  process: string
  /** Page title from the status check; replaces the process on the row, as in the app. */
  title?: string
  /** Status code worth a badge (5xx). */
  problem?: string
  /** Listening on all interfaces, so it can be opened on a phone. */
  exposed?: boolean
  status: string
  running: string
  cpu: string
  memory: string
  threads: number
  folder: string
  command: string
}

const mockEntries: MockEntry[] = [
  {
    id: 'lokal-web',
    group: 'lokal',
    label: 'Vite',
    chip: 'web',
    port: '5173',
    process: 'node · 62114',
    title: 'Lokal · Home',
    exposed: true,
    status: '200 OK · 9 ms',
    running: '2 h 14 min',
    cpu: '0.4%',
    memory: '182 MB',
    threads: 9,
    folder: '~/Code/lokal/web',
    command: 'node node_modules/.bin/vite --host',
  },
  {
    id: 'lokal-preview',
    group: 'lokal',
    label: 'Wrangler',
    chip: 'web',
    port: '4179',
    process: 'workerd · 62201',
    title: 'Lokal',
    status: '200 OK · 4 ms',
    running: '41 min',
    cpu: '0.1%',
    memory: '96 MB',
    threads: 14,
    folder: '~/Code/lokal/web',
    command: 'node node_modules/.bin/wrangler dev --port 4179',
  },
  {
    id: 'store-web',
    group: 'storefront',
    label: 'Next.js',
    chip: 'web',
    port: '3000',
    process: 'next-server · 40312',
    title: 'Storefront',
    status: '200 OK · 31 ms',
    running: '5 h 2 min',
    cpu: '1.8%',
    memory: '412 MB',
    threads: 11,
    folder: '~/Code/storefront/web',
    command: 'node node_modules/.bin/next dev',
  },
  {
    id: 'store-api',
    group: 'storefront',
    label: 'Rails',
    chip: 'api',
    port: '3001',
    process: 'puma · 40388',
    problem: '500',
    status: '500 Internal Server Error · 120 ms',
    running: '5 h 1 min',
    cpu: '0.2%',
    memory: '248 MB',
    threads: 7,
    folder: '~/Code/storefront/api',
    command: 'bin/rails server -p 3001',
  },
]

const groups = ['lokal', 'storefront']
const phoneURL = 'http://192.168.1.23:5173'

/**
 * A working miniature of the panel. Click a row for its details; watch it, open the QR code, copy. The kill control
 * morphs on mouse down; killing a watched server moves it to "Not running", as in the app. Rows come back.
 */
function MockPanel() {
  const [expanded, setExpanded] = useState<string | null>('lokal-web')
  const [watched, setWatched] = useState<string[]>(['lokal-web'])
  const [phone, setPhone] = useState<string | null>(null)
  const [confirming, setConfirming] = useState<string | null>(null)
  const [killed, setKilled] = useState<string[]>([])
  const [collapsed, setCollapsed] = useState<string[]>([])

  useEffect(() => {
    if (confirming === null) return
    const timer = setTimeout(() => setConfirming(null), 4000)
    return () => clearTimeout(timer)
  }, [confirming])

  useEffect(() => {
    if (killed.length === 0) return
    const timer = setTimeout(() => setKilled([]), 6000)
    return () => clearTimeout(timer)
  }, [killed])

  const visible = mockEntries.filter((entry) => !killed.includes(entry.id))
  const notRunning = mockEntries.filter((entry) => killed.includes(entry.id) && watched.includes(entry.id))
  const toggleWatch = (id: string) =>
    setWatched((current) => (current.includes(id) ? current.filter((other) => other !== id) : [...current, id]))

  return (
    <div className={styles.panel}>
      <div className={styles.panelHeader}>
        <span className={styles.panelTitle}>Lokal</span>
        <span className={styles.panelCount}>
          {visible.length} {visible.length === 1 ? 'port' : 'ports'}
        </span>
        <span className={styles.panelRefresh} aria-hidden="true">
          <RefreshGlyph />
        </span>
      </div>
      {notRunning.length > 0 ? (
        <div>
          <div className={styles.sectionLabel}>Not running</div>
          {notRunning.map((entry) => (
            <div key={entry.id} className={styles.placeholderRow}>
              <div className={styles.rowText}>
                <div className={styles.rowLabel}>
                  {entry.label}
                  <PinGlyph filled className={styles.rowGlyph} />
                </div>
                <div className={styles.rowDetail}>
                  <span className={styles.port}>{entry.port}</span> · not running
                </div>
              </div>
              <button
                type="button"
                className={styles.iconButton}
                aria-label={`Stop watching port ${entry.port}`}
                onClick={() => toggleWatch(entry.id)}
              >
                <PinGlyph slashed />
              </button>
            </div>
          ))}
        </div>
      ) : null}
      {groups.map((group) => {
        const entries = visible.filter((entry) => entry.group === group)
        if (entries.length === 0) return null
        const folded = collapsed.includes(group)
        return (
          <div key={group}>
            <button
              type="button"
              className={styles.group}
              aria-expanded={!folded}
              onClick={() =>
                setCollapsed((current) => (folded ? current.filter((id) => id !== group) : [...current, group]))
              }
            >
              <ChevronGlyph className={`${styles.groupChevron} ${folded ? styles.groupChevronFolded : ''}`} />
              <span>{group}</span>
              {folded ? <span className={styles.groupCount}>{entries.length}</span> : null}
            </button>
            {folded
              ? null
              : entries.map((entry) => (
                  <Row
                    key={entry.id}
                    entry={entry}
                    open={expanded === entry.id}
                    watched={watched.includes(entry.id)}
                    showsPhone={phone === entry.id}
                    confirming={confirming === entry.id}
                    onToggle={() => setExpanded((current) => (current === entry.id ? null : entry.id))}
                    onToggleWatch={() => toggleWatch(entry.id)}
                    onTogglePhone={() => setPhone((current) => (current === entry.id ? null : entry.id))}
                    onRequestKill={() => setConfirming(entry.id)}
                    onCancel={() => setConfirming(null)}
                    onConfirm={() => {
                      setConfirming(null)
                      setKilled((current) => [...current, entry.id])
                    }}
                  />
                ))}
          </div>
        )
      })}
      <div className={styles.panelFooter}>
        <Button variant="secondary" size="compact" render={<span />}>
          Settings
        </Button>
        <Button variant="secondary" size="compact" render={<span />}>
          Quit
        </Button>
      </div>
    </div>
  )
}

/** Briefly true after `confirm()`, for a copied checkmark. */
function useConfirmation(): [boolean, () => void] {
  const [on, setOn] = useState(false)
  useEffect(() => {
    if (!on) return
    const timer = setTimeout(() => setOn(false), 1400)
    return () => clearTimeout(timer)
  }, [on])
  return [on, () => setOn(true)]
}

function Row({
  entry,
  open,
  watched,
  showsPhone,
  confirming,
  onToggle,
  onToggleWatch,
  onTogglePhone,
  onRequestKill,
  onCancel,
  onConfirm,
}: {
  entry: MockEntry
  open: boolean
  watched: boolean
  showsPhone: boolean
  confirming: boolean
  onToggle: () => void
  onToggleWatch: () => void
  onTogglePhone: () => void
  onRequestKill: () => void
  onCancel: () => void
  onConfirm: () => void
}) {
  const pressOpened = useRef(false)
  const detailsID = `details-${entry.id}`
  return (
    <div className={`${styles.rowCard} ${open ? styles.rowCardOpen : ''}`}>
      <div className={styles.row}>
        <button type="button" className={styles.rowMain} aria-expanded={open} aria-controls={detailsID} onClick={onToggle}>
          <span className={styles.rowLabel}>
            {entry.label}
            {entry.chip ? <span className={styles.chip}>{entry.chip}</span> : null}
            {entry.problem ? (
              <span className={styles.problemChip}>
                <WarningGlyph />
                {entry.problem}
              </span>
            ) : null}
            {watched ? <PinGlyph filled className={styles.rowGlyph} /> : null}
            {entry.exposed ? <AntennaGlyph className={styles.rowGlyph} /> : null}
          </span>
          <span className={styles.rowDetail}>
            <span className={styles.port}>{entry.port}</span> · {entry.title ?? entry.process}
          </span>
        </button>
        <div className={styles.rowActions}>
          <a
            className={`${styles.iconButton} ${confirming ? styles.iconButtonHidden : ''}`}
            href={`http://localhost:${entry.port}`}
            target="_blank"
            rel="noreferrer"
            aria-label={`Open localhost:${entry.port} in a new tab`}
            aria-hidden={confirming}
            tabIndex={confirming ? -1 : 0}
            onClick={(event) => event.preventDefault()}
          >
            <OpenGlyph />
          </a>
          <div className={`${styles.killControl} ${confirming ? styles.killConfirming : ''}`}>
            {confirming ? (
              <button type="button" className={styles.killAction} onClick={onConfirm}>
                Kill
              </button>
            ) : null}
            <button
              type="button"
              className={styles.killToggle}
              aria-label={confirming ? 'Cancel' : `Kill ${entry.label}`}
              onMouseDown={(event) => {
                // Open on mouse down so the morph starts with no perceptible delay, as in the app.
                if (!confirming) {
                  event.preventDefault()
                  pressOpened.current = true
                  onRequestKill()
                }
              }}
              onClick={() => {
                // The release of the press that opened the capsule also fires click; ignore that one.
                if (pressOpened.current) {
                  pressOpened.current = false
                  return
                }
                if (confirming) onCancel()
              }}
              onKeyDown={(event) => {
                if (event.key === 'Escape' && confirming) onCancel()
                if ((event.key === 'Enter' || event.key === ' ') && !confirming) {
                  event.preventDefault()
                  onRequestKill()
                }
              }}
            >
              <CloseGlyph />
            </button>
          </div>
        </div>
      </div>
      <div className={styles.details} id={detailsID} inert={!open}>
        <div className={styles.detailsClip}>
          <Details entry={entry} watched={watched} showsPhone={showsPhone} onToggleWatch={onToggleWatch} onTogglePhone={onTogglePhone} />
        </div>
      </div>
    </div>
  )
}

function Details({
  entry,
  watched,
  showsPhone,
  onToggleWatch,
  onTogglePhone,
}: {
  entry: MockEntry
  watched: boolean
  showsPhone: boolean
  onToggleWatch: () => void
  onTogglePhone: () => void
}) {
  const [copiedURL, confirmURL] = useConfirmation()
  const [copiedCommand, confirmCommand] = useConfirmation()
  const [copiedAddress, confirmAddress] = useConfirmation()
  return (
    <div className={styles.detailsBody}>
      <div className={styles.stats}>
        <Stat label="Running" value={entry.running} />
        <Stat label="CPU" value={entry.cpu} />
        <Stat label="Memory" value={entry.memory} />
      </div>
      <dl className={styles.facts}>
        <dt>Status</dt>
        <dd>
          {entry.problem ? <WarningGlyph /> : <span className={styles.statusDot} />}
          {entry.status}
        </dd>
        {entry.title ? (
          <>
            <dt>Title</dt>
            <dd>{entry.title}</dd>
          </>
        ) : null}
        <dt>Address</dt>
        <dd>{entry.exposed ? 'All interfaces' : 'This Mac only'}</dd>
        <dt>Process</dt>
        <dd>
          {entry.process} · {entry.threads} threads
        </dd>
        <dt>Folder</dt>
        <dd>{entry.folder}</dd>
      </dl>
      {/* The phone panel sits outside the gap so a closed one adds no space; it brings its own top margin. */}
      <div>
      <div className={styles.wells}>
        <div className={styles.command}>
          <code>{entry.command}</code>
          <button type="button" className={`${styles.iconButton} ${styles.commandCopy}`} aria-label="Copy command" onClick={confirmCommand}>
            <Swap done={copiedCommand} icon={<CopyGlyph />} />
          </button>
        </div>
        <div className={styles.toolbar}>
          <button type="button" className={`${styles.pill} ${watched ? styles.pillOn : ''}`} aria-pressed={watched} onClick={onToggleWatch}>
            <PinGlyph filled={watched} />
            {watched ? 'Watching' : 'Watch'}
          </button>
          <button type="button" className={`${styles.pill} ${showsPhone ? styles.pillOn : ''}`} aria-pressed={showsPhone} onClick={onTogglePhone}>
            <QrGlyph />
            Phone
          </button>
          <span className={styles.toolbarSpacer} />
          <button type="button" className={styles.iconButton} aria-label="Copy URL" onClick={confirmURL}>
            <Swap done={copiedURL} icon={<LinkGlyph />} />
          </button>
          <span className={styles.iconButton} aria-hidden="true">
            <FolderGlyph />
          </span>
          <span className={styles.iconButton} aria-hidden="true">
            <CodeGlyph />
          </span>
          <span className={styles.iconButton} aria-hidden="true">
            <TerminalGlyph />
          </span>
        </div>
      </div>
      <div className={`${styles.phone} ${showsPhone ? styles.phoneOpen : ''}`} inert={!showsPhone}>
        <div className={styles.detailsClip}>
          <div className={styles.phoneBody}>
            {entry.exposed ? (
              <>
                <svg className={styles.qr} viewBox={`0 0 ${mockQrSize} ${mockQrSize}`} shapeRendering="crispEdges" role="img" aria-label={`QR code for ${phoneURL}`}>
                  <path d={mockQrPath} />
                </svg>
                <div className={styles.phoneText}>
                  <strong>Open on your phone</strong>
                  <span>Scan with a device on the same network.</span>
                  <code>{phoneURL}</code>
                  <button type="button" className={styles.pill} onClick={confirmAddress}>
                    <Swap done={copiedAddress} icon={<CopyGlyph />} />
                    {copiedAddress ? 'Copied' : 'Copy address'}
                  </button>
                </div>
              </>
            ) : (
              <p className={styles.phoneHint}>
                Only reachable from this Mac. Start the server on all interfaces, for example with <code>--host</code>, to
                open it on your phone.
              </p>
            )}
          </div>
        </div>
      </div>
      </div>
    </div>
  )
}

function Stat({ label, value }: { label: string; value: string }) {
  return (
    <div className={styles.stat}>
      <span className={styles.statValue}>{value}</span>
      <span className={styles.statLabel}>{label}</span>
    </div>
  )
}

/** An icon that crossfades to a checkmark and back. */
function Swap({ done, icon }: { done: boolean; icon: React.ReactNode }) {
  return (
    <span className={`${styles.swap} ${done ? styles.swapDone : ''}`}>
      <span className={styles.swapIcon}>{icon}</span>
      <span className={styles.swapCheck}>
        <CheckGlyph />
      </span>
    </span>
  )
}

function ChevronGlyph({ className }: { className?: string }) {
  return (
    <svg className={className} width="10" height="10" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M4 6l4 4 4-4" />
    </svg>
  )
}

function RefreshGlyph() {
  return (
    <svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M13.5 8a5.5 5.5 0 1 1-1.6-3.9" />
      <path d="M13.5 2.5v3h-3" />
    </svg>
  )
}

function OpenGlyph() {
  return (
    <svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M6 3.5H4.5A1.5 1.5 0 0 0 3 5v6.5A1.5 1.5 0 0 0 4.5 13H11a1.5 1.5 0 0 0 1.5-1.5V10" />
      <path d="M9.5 2.5H13.5V6.5M13.5 2.5L8 8" />
    </svg>
  )
}

function CloseGlyph() {
  return (
    <svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" aria-hidden="true">
      <path d="M4 4l8 8M12 4l-8 8" />
    </svg>
  )
}

function PinGlyph({ filled = false, slashed = false, className }: { filled?: boolean; slashed?: boolean; className?: string }) {
  return (
    <svg className={className} width="12" height="12" viewBox="0 0 16 16" fill={filled ? 'currentColor' : 'none'} stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M5.5 2h5l-.75 4.5L12 9H4l2.25-2.5z" />
      <path d="M8 9v5" />
      {slashed ? <path d="M2.5 2.5l11 11" fill="none" /> : null}
    </svg>
  )
}

function AntennaGlyph({ className }: { className?: string }) {
  return (
    <svg className={className} width="12" height="12" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" aria-hidden="true">
      <circle cx="8" cy="8" r="1.25" fill="currentColor" stroke="none" />
      <path d="M5.4 5.4a3.7 3.7 0 0 0 0 5.2M10.6 5.4a3.7 3.7 0 0 1 0 5.2M3.3 3.3a6.6 6.6 0 0 0 0 9.4M12.7 3.3a6.6 6.6 0 0 1 0 9.4" />
    </svg>
  )
}

function WarningGlyph() {
  return (
    <svg width="9" height="9" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true">
      <path d="M8 1.5L15 14H1z" />
    </svg>
  )
}

function QrGlyph() {
  return (
    <svg width="11" height="11" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" aria-hidden="true">
      <rect x="2" y="2" width="4.5" height="4.5" rx="0.5" />
      <rect x="9.5" y="2" width="4.5" height="4.5" rx="0.5" />
      <rect x="2" y="9.5" width="4.5" height="4.5" rx="0.5" />
      <path d="M9.5 9.5h2v2h-2zM12 12h2v2h-2z" fill="currentColor" stroke="none" />
    </svg>
  )
}

function LinkGlyph() {
  return (
    <svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" aria-hidden="true">
      <path d="M6.75 9.25l2.5-2.5" />
      <path d="M9 4.5l.9-.9a2.5 2.5 0 0 1 3.5 3.5l-.9.9M7 11.5l-.9.9a2.5 2.5 0 0 1-3.5-3.5l.9-.9" />
    </svg>
  )
}

function FolderGlyph() {
  return (
    <svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinejoin="round" aria-hidden="true">
      <path d="M2 4.5A1.5 1.5 0 0 1 3.5 3h2.6l1.4 1.5h5A1.5 1.5 0 0 1 14 6v5.5a1.5 1.5 0 0 1-1.5 1.5h-9A1.5 1.5 0 0 1 2 11.5z" />
    </svg>
  )
}

function CodeGlyph() {
  return (
    <svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M5.5 4.5L2 8l3.5 3.5M10.5 4.5L14 8l-3.5 3.5M9 3l-2 10" />
    </svg>
  )
}

function TerminalGlyph() {
  return (
    <svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <rect x="2" y="3" width="12" height="10" rx="1.5" />
      <path d="M5 6.5L7 8l-2 1.5M8.5 10h2.5" />
    </svg>
  )
}

function CopyGlyph() {
  return (
    <svg width="13" height="13" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinejoin="round" aria-hidden="true">
      <rect x="5.5" y="5.5" width="8" height="8" rx="1.5" />
      <path d="M10.5 5.5V4A1.5 1.5 0 0 0 9 2.5H4A1.5 1.5 0 0 0 2.5 4v5A1.5 1.5 0 0 0 4 10.5h1.5" />
    </svg>
  )
}

function CheckGlyph() {
  return (
    <svg width="13" height="13" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M3.5 8.5l3 3 6-7" />
    </svg>
  )
}
