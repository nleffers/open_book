module AuthenticatorsHelper
  # Black on white in dark mode too, because not every camera can read it the other way round.
  def otp_qr_code(uri)
    svg = RQRCode::QRCode.new(uri).as_svg(viewbox: true, use_path: true, fill: "fff", offset: 44, svg_attributes: { role: "img", "aria-label": "QR code" })
    svg.delete_prefix('<?xml version="1.0" standalone="yes"?>').html_safe
  end
end
