package demo;

/** Una clase real sin FluxHost (para `extends` de una clase real). */
@:keep
class Contador
{
	public var total:Int = 0;

	public function new(inicio:Int = 0)
		total = inicio;

	public function sumar(n:Int):Int
	{
		total += n;
		return total;
	}
}
