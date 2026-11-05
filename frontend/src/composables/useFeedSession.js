import { computed, nextTick, ref, watch } from 'vue'

import { trimFeed, withQueueKeys } from '../utils/feed.js'
import { scrollFeedBy } from '../utils/media.js'
import { useMediaControls } from './useMediaControls.js'
import { useReelObserver } from './useReelObserver.js'
import { useTransportClock } from './useTransportClock.js'
import { useWatchTracker } from './useWatchTracker.js'

/**
 * Shared endless-feed session for the reels and batch views.
 *
 * Owns feed state, active-index tracking, observer binding, append scheduling,
 * queue keys, trim/scroll compensation, broken-media handling, removal, and the
 * shared media/transport/watch-tracker composition. Views supply the data
 * source and keep their own filters, batch controls, menus, and templates.
 */
export function useFeedSession({
  fetchMore,
  ahead = 8,
  maxTotal = Infinity,
  maxSlides = Infinity,
  onTrim = null,
  enabled = () => true,
  isDisposed = () => false,
  initialLoading = true,
  appendWhileLoading = false,
}) {
  const feedEl = ref(null)
  const reelComps = ref([])
  const videos = ref([])
  const activeIndex = ref(0)
  const loading = ref(initialLoading)
  const loadError = ref('')
  const brokenIds = new Set()

  let nextQueueKey = 0
  let appending = false
  let starting = false

  const activeVideo = computed(() => videos.value[activeIndex.value] ?? null)
  const tracker = useWatchTracker()
  const {
    transportTime,
    transportPlaying,
    startTransportClock,
    stopTransportClock,
    transportAction,
  } = useTransportClock({ reelComps, activeIndex, activeVideo })
  const { muted, rotations, toggleMute, rotationFor, rotateActive, toggleFavorite } =
    useMediaControls({ videos, activeIndex })

  function queue(items) {
    const result = withQueueKeys(items, nextQueueKey)
    nextQueueKey = result.nextKey
    return result.videos
  }

  function onObserverIndex(idx) {
    if (idx !== activeIndex.value) {
      tracker.setPlaying(false)
      tracker.setActive(videos.value[idx]?.id ?? null)
      activeIndex.value = idx
    }
  }

  const { bindObserver, disconnectObserver } = useReelObserver({
    feedEl,
    isDisposed,
    isLoading: () => loading.value,
    onActiveIndex: onObserverIndex,
  })

  function onReelState({ index, playing }) {
    if (!isDisposed() && index === activeIndex.value) {
      tracker.setActive(videos.value[index]?.id ?? null)
      tracker.setPlaying(playing)
    }
  }

  function onReelError(video) {
    brokenIds.add(video.id)
  }

  function scrollByOne(delta) {
    scrollFeedBy(feedEl, delta)
  }

  async function append() {
    if (isDisposed() || !enabled() || appending) return 0
    appending = true
    try {
      const fresh = await fetchMore({
        videos: videos.value,
        activeIndex: activeIndex.value,
      })
      if (isDisposed() || !fresh?.length) return 0

      videos.value = [...videos.value, ...queue(fresh)]
      const trimmed = trimFeed(videos.value, activeIndex.value, maxSlides)
      videos.value = trimmed.videos
      activeIndex.value = trimmed.activeIndex

      await nextTick()
      if (isDisposed()) return 0
      if (trimmed.excess > 0) onTrim?.(trimmed.excess, feedEl)
      bindObserver()
      return fresh.length
    } finally {
      appending = false
    }
  }

  async function insertAfterActive(items) {
    if (isDisposed() || !items?.length) return 0
    const fresh = queue(items)
    videos.value = [
      ...videos.value.slice(0, activeIndex.value + 1),
      ...fresh,
      ...videos.value.slice(activeIndex.value + 1),
    ]

    const trimmed = trimFeed(videos.value, activeIndex.value, maxSlides)
    videos.value = trimmed.videos
    activeIndex.value = trimmed.activeIndex

    await nextTick()
    if (isDisposed()) return 0
    if (trimmed.excess > 0) onTrim?.(trimmed.excess, feedEl)
    bindObserver()
    return fresh.length
  }

  async function maybeAppend() {
    if (
      isDisposed() ||
      (loading.value && !appendWhileLoading) ||
      appending ||
      starting ||
      !enabled() ||
      !videos.value.length ||
      videos.value.length > maxTotal
    ) {
      return 0
    }
    if (videos.value.length - activeIndex.value - 1 > ahead) return 0

    try {
      return await append()
    } catch {
      // non-fatal: the user can keep scrolling the existing slides
      return 0
    }
  }

  watch(activeIndex, maybeAppend)

  function reset() {
    disconnectObserver()
    tracker.setPlaying(false)
    tracker.setActive(null)
    videos.value = []
    activeIndex.value = 0
  }

  function setVideos(items = []) {
    videos.value = queue(items)
    activeIndex.value = 0
  }

  async function startFeed(items = []) {
    starting = true
    try {
      disconnectObserver()
      videos.value = queue(items)
      activeIndex.value = 0
      tracker.setPlaying(false)
      tracker.setActive(videos.value[0]?.id ?? null)

      await nextTick()
      if (isDisposed()) return
      bindObserver()
      tracker.setPlaying(reelComps.value[0]?.isTracking() ?? false)
    } finally {
      starting = false
    }
  }

  async function removeVideo(videoId) {
    if (isDisposed()) return
    tracker.setPlaying(false)
    videos.value = videos.value.filter((video) => video.id !== videoId)
    if (activeIndex.value > videos.value.length - 1) {
      activeIndex.value = Math.max(0, videos.value.length - 1)
    }
    tracker.setActive(videos.value[activeIndex.value]?.id ?? null)

    await nextTick()
    if (isDisposed()) return
    bindObserver()
    const feed = feedEl.value
    if (feed) feed.scrollTo({ top: activeIndex.value * feed.clientHeight })
    tracker.setPlaying(reelComps.value[activeIndex.value]?.isTracking() ?? false)
  }

  function replaceVideo(oldId, updated) {
    for (const item of videos.value) {
      if (item.id === oldId) Object.assign(item, updated)
    }
  }

  return {
    feedEl,
    reelComps,
    videos,
    activeIndex,
    loading,
    loadError,
    brokenIds,
    activeVideo,
    tracker,
    transportTime,
    transportPlaying,
    startTransportClock,
    stopTransportClock,
    transportAction,
    muted,
    rotations,
    toggleMute,
    rotationFor,
    rotateActive,
    toggleFavorite,
    bindObserver,
    disconnectObserver,
    onReelState,
    onReelError,
    scrollByOne,
    maybeAppend,
    append,
    insertAfterActive,
    reset,
    setVideos,
    startFeed,
    removeVideo,
    replaceVideo,
  }
}
