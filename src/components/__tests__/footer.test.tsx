/**
 * @vitest-environment jsdom
 *
 * 页脚只保留面向 App 用户的支持、隐私和动态版权年份。
 */
import { screen, cleanup } from '@testing-library/react'
import { renderZh } from '../../i18n/testing'
import { afterEach, describe, expect, it } from 'vitest'
import { SiteFooter } from '../SiteFooter'

afterEach(cleanup)

describe('页脚', () => {
  it('提供同源支持中心入口', () => {
    renderZh(<SiteFooter />)
    expect(screen.getByRole('link', { name: '支持' }).getAttribute('href')).toBe('/support/')
  })

  it('提供同源隐私政策入口', () => {
    renderZh(<SiteFooter />)
    expect(screen.getByRole('link', { name: '隐私' }).getAttribute('href')).toBe('/privacy/')
  })

  it('版权年份是当前年份，不是写死的', () => {
    renderZh(<SiteFooter />)
    expect(screen.getByText(new RegExp(`© *${new Date().getFullYear()}`))).toBeTruthy()
  })
})
