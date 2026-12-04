import Foundation

/// A deliberately small "reader-ish" clean-up. It hides the two things that make long articles hard to read on a
/// phone — sticky headers and oversized overlays — without trying to extract the article itself.
enum ReaderCleanup {
    static let source = """
    (function () {
      'use strict';

      const style = document.createElement('style');
      style.id = 'zigzag-reader-cleanup';
      style.textContent = [
        'header[style*="position: fixed"], header[style*="position:fixed"], nav[style*="position: fixed"], nav[style*="position:fixed"] { display: none !important; }',
        '[class*="sticky-header"], [class*="stickyHeader"], [id*="sticky-header"], .sticky-top, .fixed-top { display: none !important; }',
        '[class*="cookie-banner"], [id*="cookie-banner"], [class*="cookie-consent"], [class*="newsletter-popup"], [class*="newsletter-modal"], [class*="paywall-overlay"], [class*="interstitial-ad"] { display: none !important; }'
      ].join('\\n');
      (document.head || document.documentElement).appendChild(style);

      // A fixed overlay that covers most of the viewport and calls itself an overlay/modal/paywall is noise here.
      const looksLikeAnOverlay = /(overlay|modal|popup|paywall|interstitial|consent|cookie)/i;
      const hideOversizedOverlays = function () {
        if (!document.body) { return; }
        const elements = document.body.querySelectorAll('*');
        for (let index = 0; index < elements.length; index += 1) {
          const element = elements[index];
          const name = (element.id || '') + ' ' + (typeof element.className === 'string' ? element.className : '');
          if (!looksLikeAnOverlay.test(name)) { continue; }
          const computed = window.getComputedStyle(element);
          if (computed.position !== 'fixed' && computed.position !== 'sticky') { continue; }
          if (computed.display === 'none' || computed.visibility === 'hidden') { continue; }
          const rect = element.getBoundingClientRect();
          if (rect.width * rect.height >= window.innerWidth * window.innerHeight * 0.7) {
            element.style.setProperty('display', 'none', 'important');
          }
        }
      };

      if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', hideOversizedOverlays, { once: true });
      } else {
        hideOversizedOverlays();
      }
    })();
    """
}
