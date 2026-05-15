const destinations = [
  {
    name: 'Sigiriya',
    tag: 'Heritage',
    image:
      'https://images.unsplash.com/photo-1663784025074-49e9e7f11f62?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&ixid=M3w3Nzg4Nzd8MHwxfHNlYXJjaHwxfHxTaWdpcml5YSUyMHJvY2slMjBmb3J0cmVzcyUyMFNyaSUyMExhbmthfGVufDF8fHx8MTc3ODI2MDc1OXww&ixlib=rb-4.1.0&q=80&w=1080',
    color: '#2176FF',
  },
  {
    name: 'Mirissa',
    tag: 'Beach',
    image:
      'https://images.unsplash.com/photo-1693307379048-890167f73704?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&ixid=M3w3Nzg4Nzd8MHwxfHNlYXJjaHwxfHxNaXJpc3NhJTIwYmVhY2glMjBTcmklMjBMYW5rYSUyMHdoYWxlfGVufDF8fHx8MTc3ODI2MDc2MHww&ixlib=rb-4.1.0&q=80&w=1080',
    color: '#33A1FD',
  },
  {
    name: 'Ella',
    tag: 'Nature',
    image:
      'https://images.unsplash.com/photo-1559372126-2e8019665b44?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&ixid=M3w3Nzg4Nzd8MHwxfHNlYXJjaHwzfHxFbGxhJTIwU3JpJTIwTGFua2ElMjB0cmFpbiUyMHRlYSUyMHBsYW50YXRpb258ZW58MXx8fHwxNzc4MjYwNzU5fDA&ixlib=rb-4.1.0&q=80&w=1080',
    color: '#40C9A2',
  },
  {
    name: 'Colombo',
    tag: 'Urban',
    image:
      'https://images.unsplash.com/photo-1579989197111-928f586796a3?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&ixid=M3w3Nzg4Nzd8MHwxfHNlYXJjaHwyfHxTcmklMjBMYW5rYSUyMGFlcmlhbCUyMGxhbmRzY2FwZSUyMGJlYWNoJTIwdGVtcGxlfGVufDF8fHx8MTc3ODI2MDc1OHww&ixlib=rb-4.1.0&q=80&w=1080',
    color: '#2176FF',
  },
  {
    name: 'Kandy',
    tag: 'Culture',
    image:
      'https://images.unsplash.com/photo-1705730428836-b54e12aa8ea5?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&ixid=M3w3Nzg4Nzd8MHwxfHNlYXJjaHwzfHxLYW5keSUyMHRlbXBsZSUyMFNyaSUyMExhbmthfGVufDF8fHx8MTc3ODI2MDc2MHww&ixlib=rb-4.1.0&q=80&w=1080',
    color: '#33A1FD',
  },
  {
    name: 'Yala',
    tag: 'Wildlife',
    image:
      'https://images.unsplash.com/photo-1734279135089-a3cb47fa52bf?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&ixid=M3w3Nzg4Nzd8MHwxfHNlYXJjaHw0fHxTcmklMjBMYW5rYSUyMGFlcmlhbCUyMGxhbmRzY2FwZSUyMGJlYWNoJTIwdGVtcGxlfGVufDF8fHx8MTc3ODI2MDc1OHww&ixlib=rb-4.1.0&q=80&w=1080',
    color: '#40C9A2',
  },
  {
    name: 'Galle',
    tag: 'Heritage',
    image:
      'https://images.unsplash.com/photo-1668912321650-9c5452a1d960?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&ixid=M3w3Nzg4Nzd8MHwxfHNlYXJjaHwyfHxNaXJpc3NhJTIwYmVhY2glMjBTcmklMjBMYW5rYSUyMHdoYWxlfGVufDF8fHx8MTc3ODI2MDc2MHww&ixlib=rb-4.1.0&q=80&w=1080',
    color: '#2176FF',
  },
  {
    name: 'Nuwara Eliya',
    tag: 'Nature',
    image:
      'https://images.unsplash.com/photo-1708174934536-a5ebd5510fa4?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&ixid=M3w3Nzg4Nzd8MHwxfHNlYXJjaHwxfHxFbGxhJTIwU3JpJTIwTGFua2ElMjB0cmFpbiUyMHRlYSUyMHBsYW50YXRpb258ZW58MXx8fHwxNzc4MjYwNzU5fDA&ixlib=rb-4.1.0&q=80&w=1080',
    color: '#33A1FD',
  },
];

export function Destinations() {
  return (
    <section className="relative py-24 bg-[#141115] overflow-hidden">
      <div className="max-w-7xl mx-auto px-6">
        {/* Section Header */}
        <div className="text-center mb-12 space-y-4">
          <h2 className="text-4xl lg:text-5xl font-bold">
            Popular{' '}
            <span className="bg-gradient-to-r from-[#2176FF] to-[#40C9A2] bg-clip-text text-transparent">
              Destinations
            </span>
          </h2>
          <p className="text-xl text-gray-400 max-w-2xl mx-auto">
            From ancient fortresses to pristine beaches — discover Sri Lanka's best
          </p>
        </div>
      </div>

      {/* Horizontal Scroll Container */}
      <div className="relative">
        {/* Gradient Fade on edges */}
        <div className="absolute left-0 top-0 bottom-0 w-32 bg-gradient-to-r from-[#141115] to-transparent z-10 pointer-events-none" />
        <div className="absolute right-0 top-0 bottom-0 w-32 bg-gradient-to-l from-[#141115] to-transparent z-10 pointer-events-none" />

        {/* Scrollable Content */}
        <div
          className="flex gap-6 overflow-x-auto pb-6 px-6"
          style={{
            scrollbarWidth: 'none',
            msOverflowStyle: 'none',
            WebkitOverflowScrolling: 'touch'
          }}
        >
          {destinations.map((destination, index) => (
            <div
              key={index}
              className="flex-shrink-0 w-[320px] group cursor-pointer"
            >
              <div className="relative rounded-2xl overflow-hidden h-[400px] bg-white/5 backdrop-blur-sm border border-white/10 hover:border-white/20 transition-all duration-300">
                {/* Image */}
                <img
                  src={destination.image}
                  alt={destination.name}
                  className="w-full h-full object-cover group-hover:scale-110 transition-transform duration-500"
                />

                {/* Gradient Overlay */}
                <div className="absolute inset-0 bg-gradient-to-t from-black/90 via-black/40 to-transparent" />

                {/* Content */}
                <div className="absolute bottom-0 left-0 right-0 p-6 space-y-3">
                  {/* Tag */}
                  <div
                    className="inline-block px-3 py-1 rounded-full text-sm border"
                    style={{
                      backgroundColor: `${destination.color}20`,
                      borderColor: `${destination.color}40`,
                      color: destination.color,
                    }}
                  >
                    {destination.tag}
                  </div>

                  {/* Name */}
                  <h3 className="text-2xl font-bold">{destination.name}</h3>
                </div>

                {/* Hover Glow */}
                <div
                  className="absolute inset-0 opacity-0 group-hover:opacity-20 blur-2xl transition-opacity duration-300"
                  style={{ backgroundColor: destination.color }}
                />
              </div>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
