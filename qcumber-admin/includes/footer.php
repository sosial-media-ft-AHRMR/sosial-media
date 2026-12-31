            </div>

            <footer class="px-4 py-3 small border-top" style="background: rgba(255, 255, 255, 0.72); border-color: var(--qc-border) !important; color: var(--qc-sage-text);">
                <div class="d-flex flex-wrap justify-content-between align-items-center gap-2">
                    <span><strong style="color: var(--qc-primary);">Qcumber</strong> Web Admin &mdash; A fresh slice of life</span>
                    <span>PHP mysqli + Bootstrap 5</span>
                </div>
            </footer>
        </main>
    </div>
</div>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
<script>
document.addEventListener('DOMContentLoaded', function () {
    const counters = document.querySelectorAll('.qc-counter[data-target]');
    const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    counters.forEach(function (el) {
        const target = parseInt(el.getAttribute('data-target') || '0', 10);
        if (isNaN(target) || target <= 0 || prefersReducedMotion) {
            el.textContent = isNaN(target) ? '0' : target.toLocaleString('id-ID');
            return;
        }

        const duration = 650;
        const startTime = performance.now();

        function step(now) {
            const elapsed = now - startTime;
            const progress = Math.min(elapsed / duration, 1);
            const eased = 1 - Math.pow(1 - progress, 3);
            const current = Math.round(eased * target);
            el.textContent = current.toLocaleString('id-ID');
            if (progress < 1) {
                requestAnimationFrame(step);
            }
        }

        requestAnimationFrame(step);
    });
});
</script>
</body>
</html>
