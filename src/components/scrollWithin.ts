type Rect = { top: number; bottom: number; left: number; right: number }

/**
 * 「nearest」式滚动，但只滚指定的容器，不碰页面。
 *
 * 原生 scrollIntoView 会把所有可滚动的祖先一起滚，包括整个页面。左栏名录在桌面端
 * 挨着展台，看不出问题；手机上它被排到展台下方，于是一打开物种页、每换一只虫，
 * 整页都被往下拽到名录那里（实测 375 宽首屏下移 113px，顶栏直接滚出视野）。
 *
 * 语义与 `block/inline: 'nearest'` 一致：已经完全可见就不动；露出一部分或在外面，
 * 就滚最小的距离让它贴边进来。返回新的 scrollTop / scrollLeft，由调用方写回 ——
 * 拆成纯函数是因为 jsdom 没有布局，只有这样才测得了数值。
 */
export function nearestScroll(
  scroll: { top: number; left: number },
  view: Rect,
  item: Rect,
): { top: number; left: number } {
  return {
    top: scroll.top + axisDelta(view.top, view.bottom, item.top, item.bottom),
    left: scroll.left + axisDelta(view.left, view.right, item.left, item.right),
  }
}

function axisDelta(viewStart: number, viewEnd: number, start: number, end: number): number {
  if (start >= viewStart && end <= viewEnd) return 0
  // 比视口还大的项：对齐起点，至少名字那头看得见
  if (end - start > viewEnd - viewStart) return start - viewStart
  return start < viewStart ? start - viewStart : end - viewEnd
}

/** 把 item 以 nearest 方式滚进 container 的可视区，只动 container 自己 */
export function scrollIntoViewWithin(container: HTMLElement, item: HTMLElement): void {
  const next = nearestScroll(
    { top: container.scrollTop, left: container.scrollLeft },
    container.getBoundingClientRect(),
    item.getBoundingClientRect(),
  )
  container.scrollTop = next.top
  container.scrollLeft = next.left
}
