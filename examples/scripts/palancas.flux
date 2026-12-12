// Las palancas y los gatillos del control (FluxScript 1.3): un cuadrado que se mueve con la
// palanca izquierda, crece con el gatillo derecho y apunta hacia donde va la palanca derecha.
// Va en mods/TuMod/scripts/ (todas las canciones) o en data/<canción>/.

var cuadro;

function onCreatePost() {
	cuadro = makeSprite(0, 0);
	cuadro.makeGraphic(60, 60, color('#33CCFF'));
	cuadro.cameras = [camHUD];
	cuadro.screenCenter();
	add(cuadro);
}

function onUpdate(elapsed) {
	// {x, y}, de -1 a 1 (abajo y derecha positivos) y ya sin la zona muerta
	var palanca = getStick();
	cuadro.x += palanca.x * 600 * elapsed;
	cuadro.y += palanca.y * 600 * elapsed;

	// de 0 a 1
	var escala = 1 + getTrigger('right');
	cuadro.scale.set(escala, escala);

	// en grados (0 es la derecha y 90 arriba), o -1 con la palanca en el centro
	var angulo = getStickAngle('right');
	if (angulo >= 0)
		cuadro.angle = -angulo;
	cuadro.alpha = 0.4 + 0.6 * getStickStrength();
}
