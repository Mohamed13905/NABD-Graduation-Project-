export const isEmail = (v: string) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v.trim());
export const isStrongPassword = (v: string) => v.length >= 8 && /\p{L}/u.test(v) && /\d/.test(v);
/** Phone number for tel: links, keeping the digits and a leading +. */
export const telHref = (phone: string) => `tel:${phone.replace(/[^+\d]/g, '')}`;
export const whatsappHref = (phone: string, text: string) => `https://wa.me/${phone.replace(/\D/g, '')}?text=${encodeURIComponent(text)}`;
