import { Component, type ReactNode } from 'react';
import { useLang } from '../i18n';

function Fallback() {
  const { t } = useLang();
  return (
    <div className="container py-5 text-center">
      <h1 className="h3">{t('This page stopped working')}</h1>
      <p>{t('Not for emergencies. In an emergency, call 123.')}</p>
      <button type="button" className="btn btn-primary" onClick={() => window.location.reload()}>{t('Reload the page')}</button>
    </div>
  );
}

/** Keeps a failure on one page from blanking the whole app. */
export class ErrorBoundary extends Component<{ children: ReactNode }, { failed: boolean }> {
  state = { failed: false };
  static getDerivedStateFromError() {
    return { failed: true };
  }
  render() {
    return this.state.failed ? <Fallback /> : this.props.children;
  }
}
