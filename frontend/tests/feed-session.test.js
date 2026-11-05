import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

import { nextTick } from 'vue'

import { useFeedSession } from '../src/composables/useFeedSession.js'
import {
  avoidRepeatFirst,
  filterBroken,
  trimFeed,
  withQueueKeys,
} from '../src/utils/feed.js'

if (typeof globalThis.document === 'undefined') {
  globalThis.document = {
    visibilityState: 'visible',
    addEventListener: () => {},
    removeEventListener: () => {},
  }
}
if (typeof globalThis.window === 'undefined') {
  globalThis.window = {
    addEventListener: () => {},
    removeEventListener: () => {},
    setInterval: () => 0,
    clearInterval: () => {},
  }
}
if (typeof globalThis.localStorage === 'undefined') {
  const store = new Map()
  globalThis.localStorage = {
    getItem: (key) => (store.has(key) ? store.get(key) : null),
    setItem: (key, value) => store.set(key, String(value)),
    removeItem: (key) => store.delete(key),
    clear: () => store.clear(),
  }
}

function video(id, overrides = {}) {
  return {
    id,
    filename: `${id}.mp4`,
    relpath: `${id}.mp4`,
    type: 'video',
    favorite: false,
    ...overrides,
  }
}

function videos(...ids) {
  return ids.map((id) => video(id))
}

function installObserverStub() {
  const created = []
  class FakeIntersectionObserver {
    constructor(callback, options) {
      this.callback = callback
      this.options = options
      this.observed = []
      this.disconnected = false
      created.push(this)
    }

    observe(node) {
      this.observed.push(node)
    }

    disconnect() {
      this.disconnected = true
    }
  }
  const original = globalThis.IntersectionObserver
  globalThis.IntersectionObserver = FakeIntersectionObserver
  return {
    created,
    restore() {
      globalThis.IntersectionObserver = original
    },
  }
}

function fakeFeed(count) {
  const reels = Array.from({ length: count }, () => ({}))
  return {
    clientHeight: 100,
    scrollTop: 0,
    scrolledTo: null,
    querySelectorAll: () => reels,
    scrollTo({ top }) {
      this.scrolledTo = top
    },
  }
}

test('withQueueKeys assigns unique monotonic keys without mutating input', () => {
  const source = videos('a', 'b')
  const result = withQueueKeys(source, 4)

  assert.deepEqual(result.videos.map((item) => item.queueKey), [4, 5])
  assert.equal(result.nextKey, 6)
  assert.equal('queueKey' in source[0], false)
  assert.notEqual(result.videos[0], source[0])
})

test('trimFeed keeps small feeds and reports the removed slides', () => {
  const source = videos('a', 'b', 'c')

  const untouched = trimFeed(source, 1, 5)
  assert.equal(untouched.videos, source)
  assert.equal(untouched.activeIndex, 1)
  assert.equal(untouched.excess, 0)

  const atCap = trimFeed(source, 1, 3)
  assert.equal(atCap.videos, source)
  assert.equal(atCap.excess, 0)

  const trimmed = trimFeed(source, 2, 1)
  assert.deepEqual(trimmed.videos.map((item) => item.id), ['c'])
  assert.equal(trimmed.activeIndex, 0)
  assert.equal(trimmed.excess, 2)
  assert.deepEqual(source.map((item) => item.id), ['a', 'b', 'c'])
})

test('trimFeed clamps the active index at zero and ignores an infinite cap', () => {
  const source = videos('a', 'b', 'c', 'd')

  const trimmed = trimFeed(source, 0, 2)
  assert.deepEqual(trimmed.videos.map((item) => item.id), ['c', 'd'])
  assert.equal(trimmed.activeIndex, 0)
  assert.equal(trimmed.excess, 2)

  const unlimited = trimFeed(source, 3, Infinity)
  assert.equal(unlimited.videos, source)
  assert.equal(unlimited.activeIndex, 3)
  assert.equal(unlimited.excess, 0)
})

test('filterBroken keeps playable slides and never mutates the input', () => {
  const source = videos('a', 'b', 'c')
  const broken = new Set(['b'])

  const result = filterBroken(source, broken)
  assert.deepEqual(result.map((item) => item.id), ['a', 'c'])
  assert.equal(source.length, 3)
  assert.equal(broken.has('b'), true)
})

test('avoidRepeatFirst swaps the first slide across a round boundary', () => {
  const source = videos('a', 'b', 'c')

  const avoided = avoidRepeatFirst(source, 'a')
  assert.deepEqual(avoided.map((item) => item.id), ['b', 'a', 'c'])
  assert.deepEqual(source.map((item) => item.id), ['a', 'b', 'c'])

  const single = avoidRepeatFirst(videos('a'), 'a')
  assert.deepEqual(single.map((item) => item.id), ['a'])

  const repeated = avoidRepeatFirst(videos('a', 'a'), 'a')
  assert.deepEqual(repeated.map((item) => item.id), ['a', 'a'])
})

test('a new session starts empty, loading, and without an active video', () => {
  const session = useFeedSession({ fetchMore: async () => [] })

  assert.equal(session.videos.value.length, 0)
  assert.equal(session.activeIndex.value, 0)
  assert.equal(session.activeVideo.value, null)
  assert.equal(session.loading.value, true)
  assert.equal(session.loadError.value, '')
})

test('append adds queue-keyed slides and returns how many were added', async () => {
  const batches = [videos('a', 'b'), videos('c')]
  const session = useFeedSession({
    fetchMore: async () => batches.shift(),
    initialLoading: false,
  })

  assert.equal(await session.append(), 2)
  assert.deepEqual(session.videos.value.map((item) => item.id), ['a', 'b'])
  const firstKeys = session.videos.value.map((item) => item.queueKey)
  assert.equal(new Set(firstKeys).size, 2)

  assert.equal(await session.append(), 1)
  assert.deepEqual(session.videos.value.map((item) => item.id), ['a', 'b', 'c'])
  const allKeys = session.videos.value.map((item) => item.queueKey)
  assert.equal(new Set(allKeys).size, 3)
  assert.ok(allKeys[2] > Math.max(...firstKeys))
})

test('maybeAppend waits for the remaining-slide threshold', async () => {
  let calls = 0
  const session = useFeedSession({
    fetchMore: async () => {
      calls += 1
      return videos(`new${calls}`)
    },
    ahead: 8,
    initialLoading: true,
  })
  session.setVideos(videos(...Array.from({ length: 10 }, (_, i) => `v${i}`)))

  await nextTick()
  assert.equal(await session.maybeAppend(), 0)
  assert.equal(calls, 0)

  session.activeIndex.value = 1 // nine slides remain after the active one
  assert.equal(await session.maybeAppend(), 0)
  assert.equal(calls, 0)

  session.activeIndex.value = 2 // eight remaining, at the threshold
  session.loading.value = false
  assert.equal(await session.maybeAppend(), 1)
  assert.equal(calls, 1)
  assert.equal(session.videos.value.length, 11)
})

test('maybeAppend respects maxTotal, enabled, loading, and disposal', async () => {
  let calls = 0
  let disposed = false
  let enabled = true
  const session = useFeedSession({
    fetchMore: async () => {
      calls += 1
      return videos('new')
    },
    maxTotal: 5,
    enabled: () => enabled,
    isDisposed: () => disposed,
    initialLoading: true,
  })
  session.setVideos(videos('a', 'b', 'c', 'd', 'e', 'f'))
  await nextTick()

  session.loading.value = false
  assert.equal(await session.maybeAppend(), 0)
  assert.equal(calls, 0)

  session.videos.value = videos('a', 'b', 'c', 'd')
  session.activeIndex.value = 3
  enabled = false
  assert.equal(await session.maybeAppend(), 0)
  assert.equal(calls, 0)

  enabled = true
  session.loading.value = true
  assert.equal(await session.maybeAppend(), 0)
  assert.equal(calls, 0)

  session.loading.value = false
  disposed = true
  assert.equal(await session.maybeAppend(), 0)
  assert.equal(calls, 0)
})

test('appendWhileLoading lets batch feeds preload during the initial load', async () => {
  let calls = 0
  const session = useFeedSession({
    fetchMore: async () => {
      calls += 1
      return videos('b')
    },
    initialLoading: true,
    appendWhileLoading: true,
  })
  session.setVideos(videos('a'))

  assert.equal(await session.maybeAppend(), 1)
  assert.equal(calls, 1)
  assert.deepEqual(session.videos.value.map((item) => item.id), ['a', 'b'])
})

test('maybeAppend skips empty feeds and swallows fetch failures', async () => {
  let calls = 0
  const failing = useFeedSession({
    fetchMore: async () => {
      calls += 1
      throw new Error('offline')
    },
    initialLoading: false,
  })

  assert.equal(await failing.maybeAppend(), 0)
  assert.equal(calls, 0)

  failing.setVideos(videos('a'))
  assert.equal(await failing.maybeAppend(), 0)
  assert.equal(calls, 1)
  assert.deepEqual(failing.videos.value.map((item) => item.id), ['a'])
})

test('append trims to maxSlides, adjusts the active index, and reports the excess', async () => {
  const observer = installObserverStub()
  try {
    let trimmed = null
    const feed = fakeFeed(5)
    const session = useFeedSession({
      fetchMore: async () => videos('x', 'y', 'z'),
      maxSlides: 5,
      onTrim: (excess, feedEl) => {
        trimmed = { excess, el: feedEl.value }
      },
      initialLoading: true,
    })
    session.feedEl.value = feed
    session.setVideos(videos('a', 'b', 'c', 'd'))
    session.activeIndex.value = 2
    await nextTick() // let the threshold watcher no-op while loading

    session.loading.value = false
    assert.equal(await session.append(), 3)
    assert.deepEqual(session.videos.value.map((item) => item.id), ['c', 'd', 'x', 'y', 'z'])
    assert.equal(session.activeIndex.value, 0)
    assert.equal(trimmed.excess, 2)
    assert.equal(trimmed.el, session.feedEl.value)
  } finally {
    observer.restore()
  }
})

test('append does not call onTrim when the feed stays under the cap', async () => {
  let trims = 0
  const session = useFeedSession({
    fetchMore: async () => videos('b'),
    maxSlides: 10,
    onTrim: () => {
      trims += 1
    },
    initialLoading: false,
  })
  session.setVideos(videos('a'))

  assert.equal(await session.append(), 1)
  assert.equal(trims, 0)
})

test('insertAfterActive places new slides after the active one and trims', async () => {
  const session = useFeedSession({
    fetchMore: async () => [],
    maxSlides: 4,
    initialLoading: true,
  })
  session.setVideos(videos('a', 'b', 'c'))
  session.activeIndex.value = 1
  await nextTick()

  session.loading.value = false
  assert.equal(await session.insertAfterActive(videos('x')), 1)
  assert.deepEqual(session.videos.value.map((item) => item.id), ['a', 'b', 'x', 'c'])
  assert.equal(session.activeIndex.value, 1)

  assert.equal(await session.insertAfterActive(videos('y')), 1)
  assert.deepEqual(session.videos.value.map((item) => item.id), ['b', 'y', 'x', 'c'])
  assert.equal(session.activeIndex.value, 0)
})

test('insertAfterActive ignores empty inserts and disposed sessions', async () => {
  let disposed = false
  const session = useFeedSession({
    fetchMore: async () => [],
    isDisposed: () => disposed,
    initialLoading: false,
  })
  session.setVideos(videos('a'))

  assert.equal(await session.insertAfterActive([]), 0)
  assert.deepEqual(session.videos.value.map((item) => item.id), ['a'])

  disposed = true
  assert.equal(await session.insertAfterActive(videos('b')), 0)
  assert.deepEqual(session.videos.value.map((item) => item.id), ['a'])
})

test('startFeed queues slides, binds the observer, and reset disposes it', async () => {
  const observer = installObserverStub()
  try {
    const session = useFeedSession({ fetchMore: async () => [] })
    const feed = fakeFeed(3)
    session.feedEl.value = feed

    await session.startFeed(videos('a', 'b', 'c'))

    assert.deepEqual(session.videos.value.map((item) => item.id), ['a', 'b', 'c'])
    assert.equal(session.activeIndex.value, 0)
    assert.equal(observer.created.length, 1)
    assert.equal(observer.created[0].options.root, session.feedEl.value)
    assert.equal(observer.created[0].options.root.clientHeight, 100)
    assert.equal(observer.created[0].observed.length, 3)

    session.reset()
    assert.equal(observer.created[0].disconnected, true)
    assert.equal(session.videos.value.length, 0)
    assert.equal(session.activeIndex.value, 0)
    assert.equal(session.activeVideo.value, null)
  } finally {
    observer.restore()
  }
})

test('startFeed does not trigger the threshold watcher', async () => {
  const observer = installObserverStub()
  try {
    let calls = 0
    const session = useFeedSession({
      fetchMore: async () => {
        calls += 1
        return videos('fresh')
      },
      initialLoading: false,
      appendWhileLoading: true,
    })
    session.feedEl.value = fakeFeed(2)
    await session.startFeed(videos('a', 'b'))
    session.activeIndex.value = 1
    await session.startFeed(videos('c', 'd'))
    await nextTick()

    assert.equal(calls, 0, 'starting a new feed must not append on its own')
  } finally {
    observer.restore()
  }
})

test('the observer callback moves the active index only on a real change', async () => {
  const observer = installObserverStub()
  try {
    const session = useFeedSession({
      fetchMore: async () => [],
      initialLoading: false,
    })
    session.feedEl.value = fakeFeed(3)
    await session.startFeed(videos('a', 'b', 'c'))

    const active = observer.created[0]
    active.callback([
      { isIntersecting: true, intersectionRatio: 0.9, target: { dataset: { index: '2' } } },
      { isIntersecting: true, intersectionRatio: 0.1, target: { dataset: { index: '1' } } },
    ])
    assert.equal(session.activeIndex.value, 2)

    active.callback([
      { isIntersecting: false, intersectionRatio: 0.9, target: { dataset: { index: '0' } } },
    ])
    assert.equal(session.activeIndex.value, 2)
  } finally {
    observer.restore()
  }
})

test('removeVideo drops a slide, clamps the index, rescrolls, and rebinds', async () => {
  const observer = installObserverStub()
  try {
    const session = useFeedSession({
      fetchMore: async () => [],
      initialLoading: true,
    })
    const feed = fakeFeed(3)
    session.feedEl.value = feed
    await session.startFeed(videos('a', 'b', 'c'))
    session.activeIndex.value = 2
    await nextTick() // let the threshold watcher no-op while loading

    await session.removeVideo('c')
    assert.deepEqual(session.videos.value.map((item) => item.id), ['a', 'b'])
    assert.equal(session.activeIndex.value, 1)
    assert.equal(feed.scrolledTo, 100)
    assert.equal(observer.created.length, 2)

    await session.removeVideo('a')
    assert.deepEqual(session.videos.value.map((item) => item.id), ['b'])
    assert.equal(session.activeIndex.value, 0)
    assert.equal(feed.scrolledTo, 0)
  } finally {
    observer.restore()
  }
})

test('removeVideo stops after disposal and replacement updates in place', async () => {
  let disposed = false
  const session = useFeedSession({
    fetchMore: async () => [],
    isDisposed: () => disposed,
    initialLoading: false,
  })
  session.setVideos(videos('a', 'b'))
  const queued = session.videos.value[0]

  session.replaceVideo('a', { id: 'moved', relpath: 'F/moved.mp4', url: '/videos/F/moved.mp4' })
  assert.equal(session.videos.value[0].id, 'moved')
  assert.equal(session.videos.value[0].queueKey, queued.queueKey)

  disposed = true
  await session.removeVideo('moved')
  assert.equal(session.videos.value.length, 2)
})

test('both feed views delegate session mechanics to useFeedSession', () => {
  const views = ['ReelsView.vue', 'BatchView.vue'].map((name) => ({
    name,
    source: readFileSync(new URL(`../src/views/${name}`, import.meta.url), 'utf8'),
  }))

  const forbidden = [
    /composables\/useReelObserver\.js/,
    /composables\/useWatchTracker\.js/,
    /composables\/useTransportClock\.js/,
    /composables\/useMediaControls\.js/,
    /function\s+onObserverIndex/,
    /function\s+onReelState/,
    /function\s+onReelError/,
    /function\s+scrollByOne/,
    /\bAHEAD\b/,
    /\bnextQueueKey\b/,
    /function\s+trimFront/,
    /function\s+syncScrollAfterTrim/,
    /watch\(\s*activeIndex/,
    /new IntersectionObserver/,
    /queueKey:\s*\+\+/,
  ]

  for (const { name, source } of views) {
    assert.match(source, /composables\/useFeedSession\.js/, `${name} imports useFeedSession`)
    for (const pattern of forbidden) {
      assert.doesNotMatch(source, pattern, `${name} still defines ${pattern}`)
    }
  }
})

test('disposed sessions stop appending without touching the feed', async () => {
  let disposed = false
  let calls = 0
  const session = useFeedSession({
    fetchMore: async () => {
      calls += 1
      return videos('b')
    },
    isDisposed: () => disposed,
    initialLoading: false,
  })
  session.setVideos(videos('a'))

  disposed = true
  assert.equal(await session.append(), 0)
  assert.equal(calls, 0)
  assert.deepEqual(session.videos.value.map((item) => item.id), ['a'])
})
