// JavaScript para el menú hamburguesa

document.addEventListener('DOMContentLoaded', function() {
    // Elementos del menú
    const menuToggle = document.getElementById('menuToggle');
    const menuOverlay = document.getElementById('menuOverlay');
    const closeMenu = document.getElementById('closeMenu');
    const menuLinks = menuOverlay.querySelectorAll('a');

    // Función para abrir/cerrar el menú
    function toggleMenu() {
        menuOverlay.classList.toggle('active');
        document.body.classList.toggle('menu-open');
    }

    // Event listeners
    menuToggle.addEventListener('click', toggleMenu);
    closeMenu.addEventListener('click', toggleMenu);

    // Cerrar menú al hacer click en un enlace
    menuLinks.forEach(link => {
        link.addEventListener('click', toggleMenu);
    });

    // Cerrar menú al hacer click fuera
    document.addEventListener('click', function(event) {
        if (!menuOverlay.contains(event.target) && !menuToggle.contains(event.target)) {
            if (menuOverlay.classList.contains('active')) {
                toggleMenu();
            }
        }
    });

    // Animación suave al desplazarse
    document.querySelectorAll('a[href^="#"]').forEach(anchor => {
        anchor.addEventListener('click', function(e) {
            e.preventDefault();
            const target = document.querySelector(this.getAttribute('href'));

            if (target) {
                target.scrollIntoView({
                    behavior: 'smooth',
                    block: 'start'
                });
            }
        });
    });

    // Animación de entrada para las tarjetas de noticias
    const newsCards = document.querySelectorAll('.news-card');

    const observerOptions = {
        threshold: 0.1,
        rootMargin: '0px 0px -50px 0px'
    };

    const observer = new IntersectionObserver(function(entries) {
        entries.forEach(entry => {
            if (entry.isIntersecting) {
                entry.target.style.opacity = '1';
                entry.target.style.transform = 'translateY(0)';
            }
        });
    }, observerOptions);

    newsCards.forEach((card, index) => {
        card.style.opacity = '0';
        card.style.transform = 'translateY(30px)';
        card.style.transition = `opacity 0.5s ease ${index * 0.1}s, transform 0.5s ease ${index * 0.1}s`;
        observer.observe(card);
    });

    // Animación para la imagen principal de Cocobot
    const heroImage = document.querySelector('.welcome-section img');

    if (heroImage) {
        heroImage.style.transition = 'transform 0.5s ease';
    }

    // Efecto hover en las imágenes de noticias
    document.querySelectorAll('.news-card img').forEach(img => {
        img.addEventListener('mouseenter', function() {
            this.style.transform = 'scale(1.05)';
        });

        img.addEventListener('mouseleave', function() {
            this.style.transform = 'scale(1)';
        });
    });

    // Estadísticas animadas
    const stats = document.querySelectorAll('.stat-number');

    stats.forEach(stat => {
        const target = parseInt(stat.getAttribute('data-target'));
        const duration = 2000;
        const increment = target / (duration / 16);
        let current = 0;

        const updateCount = () => {
            current += increment;

            if (current < target) {
                stat.textContent = Math.floor(current) + '+';
                requestAnimationFrame(updateCount);
            } else {
                stat.textContent = target + '+';
            }
        };

        // Observador para activar las estadísticas
        const statObserver = new IntersectionObserver(function(entries) {
            if (entries[0].isIntersecting) {
                updateCount();
                statObserver.disconnect();
            }
        });

        statObserver.observe(stat);
    });

    // Mensaje de bienvenida animado
    const welcomeSection = document.querySelector('.welcome-section');

    if (welcomeSection) {
        welcomeSection.style.animation = 'fadeInUp 1s ease';
    }

    // Agregar estilos dinámicos
    const style = document.createElement('style');
    style.textContent = `
        @keyframes fadeInUp {
            from {
                opacity: 0;
                transform: translateY(20px);
            }
            to {
                opacity: 1;
                transform: translateY(0);
            }
        }

        @keyframes pulse {
            0%, 100% {
                transform: scale(1);
            }
            50% {
                transform: scale(1.05);
            }
        }

        .animate-pulse {
            animation: pulse 2s infinite;
        }
    `;

    document.head.appendChild(style);
});