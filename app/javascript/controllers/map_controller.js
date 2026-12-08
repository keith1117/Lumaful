import { Controller } from "@hotwired/stimulus"

const MAPBOX_GL_VERSION = "v3.9.0"
const MAPBOX_GL_BASE = `https://api.mapbox.com/mapbox-gl-js/${MAPBOX_GL_VERSION}`
let mapboxLoader

// Loads Mapbox GL JS from Mapbox's CDN the first time a map is shown, so
// pages without a map never download it.
function loadMapbox() {
  mapboxLoader ||= new Promise((resolve, reject) => {
    const stylesheet = document.createElement("link")
    stylesheet.rel = "stylesheet"
    stylesheet.href = `${MAPBOX_GL_BASE}/mapbox-gl.css`
    document.head.append(stylesheet)

    const script = document.createElement("script")
    script.src = `${MAPBOX_GL_BASE}/mapbox-gl.js`
    script.onload = () => resolve(window.mapboxgl)
    script.onerror = reject
    document.head.append(script)
  })
  return mapboxLoader
}

// Draws either one event's venue (latitude/longitude values) or a pin per
// event with a popup linking to it (pins value).
export default class extends Controller {
  static values = { token: String, latitude: Number, longitude: Number, pins: Array }

  async connect() {
    if (!this.tokenValue) return

    const mapboxgl = await loadMapbox()
    mapboxgl.accessToken = this.tokenValue
    this.map = new mapboxgl.Map({ container: this.element, style: "mapbox://styles/mapbox/streets-v12" })

    if (this.hasPinsValue) {
      this.showPins(mapboxgl)
    } else {
      this.showVenue(mapboxgl)
    }
  }

  disconnect() {
    this.map?.remove()
  }

  showVenue(mapboxgl) {
    const venue = [this.longitudeValue, this.latitudeValue]
    new mapboxgl.Marker().setLngLat(venue).addTo(this.map)
    this.map.jumpTo({ center: venue, zoom: 15 })
  }

  showPins(mapboxgl) {
    const bounds = new mapboxgl.LngLatBounds()
    this.pinsValue.forEach((pin) => {
      const position = [pin.longitude, pin.latitude]
      new mapboxgl.Marker().setLngLat(position).setPopup(this.popupFor(mapboxgl, pin)).addTo(this.map)
      bounds.extend(position)
    })
    this.map.fitBounds(bounds, { padding: 60, maxZoom: 15, duration: 0 })
  }

  popupFor(mapboxgl, pin) {
    const content = document.createElement("div")
    const title = document.createElement("strong")
    title.textContent = pin.title
    content.append(title)
    if (pin.date) {
      const date = document.createElement("p")
      date.textContent = pin.date
      content.append(date)
    }
    const link = document.createElement("a")
    link.href = pin.url
    link.textContent = "View event"
    content.append(link)
    return new mapboxgl.Popup({ offset: 24 }).setDOMContent(content)
  }
}
