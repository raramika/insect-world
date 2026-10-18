import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import App from './App'
import { INSECTS } from './data/insects.zh'
import { LocaleProvider } from './i18n/LocaleProvider'
import { zh } from './i18n/zh'
import { registerServiceWorker } from './registerServiceWorker'
import './styles/global.css'

const loadGuide = (id: string) => import('./data/guides.zh').then((m) => m.getGuide(id))

const el = document.getElementById('root')
if (!el) throw new Error('缺少 #root 挂载点')

createRoot(el).render(
  <StrictMode>
    <LocaleProvider value={{ locale: 'zh', dict: zh, insects: INSECTS, loadGuide }}>
      <App />
    </LocaleProvider>
  </StrictMode>,
)

registerServiceWorker()
