import s from './SiteFooter.module.css'
import { useT } from '../i18n/useT'

/**
 * 页面最下端的一行：站名、年份、支持与隐私入口。
 * 对外页面只呈现 App 产品，不展示实现仓库或源码项目。
 */
export function SiteFooter() {
  const t = useT()
  return (
    <footer className={s.footer}>
      <span>
        {t('brand.name')} © {new Date().getFullYear()}
      </span>
      <span className={s.sep} aria-hidden="true">
        ·
      </span>
      <a className={s.link} href="/support/">
        {t('footer.support')}
      </a>
      <span className={s.sep} aria-hidden="true">
        ·
      </span>
      <a className={s.link} href="/privacy/">
        {t('footer.privacy')}
      </a>
    </footer>
  )
}
