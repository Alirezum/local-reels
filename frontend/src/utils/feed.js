/** Pure feed-session helpers shared by the reels and batch views. */

/**
 * Assign a stable, monotonically increasing queue key to each slide.
 * Returns new objects and the next unused key; does not mutate the input.
 */
export function withQueueKeys(videos, nextKey) {
  let key = nextKey
  const queued = videos.map((video) => ({ ...video, queueKey: key++ }))
  return { videos: queued, nextKey: key }
}

/**
 * Trim the oldest slides so the feed holds at most `maxSlides` items.
 * Adjusts the active index by the number removed and reports the excess.
 */
export function trimFeed(videos, activeIndex, maxSlides) {
  if (!Number.isFinite(maxSlides) || videos.length <= maxSlides) {
    return { videos, activeIndex, excess: 0 }
  }
  const excess = videos.length - maxSlides
  return {
    videos: videos.slice(excess),
    activeIndex: Math.max(0, activeIndex - excess),
    excess,
  }
}

/** Return only the videos whose IDs are not in the broken set. */
export function filterBroken(videos, brokenIds) {
  return videos.filter((video) => !brokenIds.has(video.id))
}

/**
 * Avoid replaying the same video across a round boundary by swapping the
 * first slide when it matches the last slide of the previous round.
 */
export function avoidRepeatFirst(round, lastVideoId) {
  const result = [...round]
  if (result.length > 1 && lastVideoId && result[0].id === lastVideoId) {
    const swap = result.findIndex((video) => video.id !== lastVideoId)
    if (swap > 0) [result[0], result[swap]] = [result[swap], result[0]]
  }
  return result
}
