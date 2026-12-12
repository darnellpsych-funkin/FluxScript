import fluxscript.FluxGamepad;

/** La cuenta de las palancas (FluxGamepad, sin Flixel). */
class TestGamepad
{
	static function near(a:Float, b:Float):Bool
		return Math.abs(a - b) < 1e-6;

	public static function run(check:(Bool, String) -> Void):Void
	{
		FluxGamepad.deadZone = 0.25;
		FluxGamepad.outerZone = 0.95;
		var v = FluxGamepad.scaled(0, 0);
		check(v.x == 0 && v.y == 0, 'palanca en el centro');
		v = FluxGamepad.scaled(0.2, 0);
		check(v.x == 0 && v.y == 0, 'palanca en la zona muerta');
		v = FluxGamepad.scaled(0.15, 0.15);
		check(v.x == 0 && v.y == 0, 'zona muerta redonda (0.15, 0.15 mide 0.21)');
		v = FluxGamepad.scaled(0.6, 0);
		check(near(v.x, 0.5) && v.y == 0, 'a la mitad: ' + v.x);
		v = FluxGamepad.scaled(0.95, 0);
		check(near(v.x, 1), 'entera en 0.95: ' + v.x);
		v = FluxGamepad.scaled(1, 1);
		check(near(FluxGamepad.strengthOf(v), 1), 'en diagonal no pasa de 1: ' + FluxGamepad.strengthOf(v));
		v = FluxGamepad.scaled(0, -0.6);
		check(near(v.y, -0.5) && v.x == 0, 'arriba es negativo: ' + v.y);
		v = FluxGamepad.scaled(Math.NaN, 5);
		check(v.x == 0 && near(v.y, 1), 'NaN y valores fuera de -1..1');
		check(Math.isNaN(FluxGamepad.angleOf({x: 0, y: 0})), 'ángulo en el centro');
		check(near(FluxGamepad.angleOf({x: 1, y: 0}), 0), 'ángulo a la derecha');
		check(near(FluxGamepad.angleOf({x: 0, y: -1}), 90), 'ángulo arriba');
		check(near(FluxGamepad.angleOf({x: -1, y: 0}), 180), 'ángulo a la izquierda');
		check(near(FluxGamepad.angleOf({x: 0, y: 1}), 270), 'ángulo abajo');
		check(near(FluxGamepad.angleOf({x: 0.5, y: 0.5}), 315), 'ángulo abajo a la derecha');
		check(FluxGamepad.isLeft(null) && FluxGamepad.isLeft(true) && FluxGamepad.isLeft('left'), 'izquierda por defecto');
		check(!FluxGamepad.isLeft(false) && !FluxGamepad.isLeft('right') && !FluxGamepad.isLeft('Right'), 'derecha con false o "right"');
		check(FluxGamepad.isLeft('LEFT') && FluxGamepad.isLeft(0) && FluxGamepad.isLeft(1) && FluxGamepad.isLeft(''), 'izquierda con otros valores');
		check(FluxGamepad.idOf(null) == null && FluxGamepad.idOf(2) == 2 && FluxGamepad.idOf(1.0) == 1 && FluxGamepad.idOf('x') == null, 'número del control');
		FluxGamepad.deadZone = 0.5;
		v = FluxGamepad.scaled(0.45, 0);
		check(v.x == 0, 'otra zona muerta');
		FluxGamepad.deadZone = 0.25;

		// desde un script, con las funciones que pone FluxFlixel (aquí a mano, sin Flixel)
		var script = new fluxscript.FluxScript("
			var p = getStick();
			a = p.x;
			b = p.y;
			c = getStickAngle();
		", 'palancas.flux');
		script.set('getStick', function(?side:Dynamic = true, ?gamepad:Dynamic) return FluxGamepad.scaled(0.6, 0));
		script.set('getStickAngle', function(?side:Dynamic = true, ?gamepad:Dynamic):Float {
			var value = FluxGamepad.angleOf(FluxGamepad.scaled(0, 0));
			return Math.isNaN(value) ? -1 : value;
		});
		check(script.execute(), 'el script de las palancas carga');
		check(near(script.get('a'), 0.5) && script.get('b') == 0 && script.get('c') == -1, 'getStick().x en un script: ' + script.get('a'));
	}
}
